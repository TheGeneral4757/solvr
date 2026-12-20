//! Every command as a function returning one JSON value. The CLI and the MCP server both call these.

use anyhow::{anyhow, bail, Context, Result};
use core_link::{backup, doc, log, notes, state, storage, study, update, usb::Device};
use serde_json::{json, Map, Value};
use std::path::{Path, PathBuf};

pub const REPO: &str = "TheGeneral4757/solvr";
const CREDITS: &str = include_str!(concat!(env!("OUT_DIR"), "/credits.txt"));

pub fn default_lib() -> std::path::PathBuf {
    dirs::data_dir().unwrap_or_else(|| ".".into()).join("solvr-link")
}

fn to(v: impl serde::Serialize) -> Result<Value> {
    Ok(serde_json::to_value(v)?)
}

pub fn info(dev: &dyn Device) -> Result<Value> {
    to(dev.info()?)
}

pub fn ls(dev: &dyn Device, dir: &str) -> Result<Value> {
    Ok(json!({"dir": dir, "entries": dev.list(dir)?}))
}

pub fn read_state(dev: &dyn Device) -> Result<Value> {
    Ok(state::read(dev)?.unwrap_or(Value::Null))
}

/// What was solved, by solver, topic and ISO week (from the saved state).
pub fn study_stats(dev: &dyn Device) -> Result<Value> {
    Ok(study::summarize(&state::read(dev)?.unwrap_or(Value::Null), &study::this_week()))
}

pub fn backup(lib: &Path, dev: &dyn Device, by: &str) -> Result<Value> {
    let b = backup::run(lib, dev, by)?;
    to(b)
}

pub fn backups(lib: &Path) -> Result<Value> {
    Ok(json!({"backups": backup::list(lib)?}))
}

pub fn restore(lib: &Path, dev: &dyn Device, which: &str, by: &str) -> Result<Value> {
    backup::restore(lib, dev, which, by)?;
    Ok(json!({"restored": which}))
}

pub fn send_note(lib: &Path, dev: &dyn Device, title: &str, body: &str, kind: &str, by: &str) -> Result<Value> {
    if !matches!(kind, "note" | "problem") {
        bail!("kind must be note or problem");
    }
    let id = state::add_inbox(dev, kind, title, body, by)?;
    log::write(lib, by, "send-note", &format!("{kind} \"{title}\" ({id})"))?;
    Ok(json!({"id": id, "kind": kind, "title": title}))
}

/// Upload a PC file. Refuses to overwrite unless `force`.
pub fn send_file(lib: &Path, dev: &dyn Device, file: &Path, dir: &str, force: bool, by: &str) -> Result<Value> {
    let name = file.file_name().and_then(|n| n.to_str()).ok_or_else(|| anyhow!("bad file name"))?;
    let data = std::fs::read(file).with_context(|| format!("cannot read {}", file.display()))?;
    let path = format!("{}/{name}", dir.trim_end_matches('/'));
    let exists = dev.list(dir)?.iter().any(|e| e.name == name);
    if path == "/Solvr.tns" {
        bail!("use install to replace Solvr.tns (it keeps your saved data)");
    }
    if exists && !force {
        bail!("{path} already exists on the calculator (use --force to overwrite)");
    }
    storage::check_room(dev, data.len() as u64)?;
    dev.upload(&path, &data)?;
    let s = storage::record_sent(lib, name, &path, data.len() as u64, by)?;
    log::write(lib, by, "send", &format!("{path} ({} bytes)", data.len()))?;
    to(s)
}

/// Convert a PDF to viewer parts. With `out` the parts are written there and the calculator is not needed.
pub fn convert_doc(file: &Path, out: &Path) -> Result<Value> {
    let (c, _) = convert(file, None)?;
    std::fs::create_dir_all(out)?;
    for p in &c.parts {
        std::fs::write(out.join(&p.name), &p.bytes)?;
    }
    Ok(summary("converted", &c, &[]))
}

fn convert(file: &Path, name: Option<&str>) -> Result<(doc::Converted, String)> {
    let ext = file.extension().and_then(|e| e.to_str()).unwrap_or("").to_ascii_lowercase();
    if ext != "pdf" {
        bail!("only PDF is supported for now (slides: export to PDF first; PowerPoint/LibreOffice conversion comes later)");
    }
    let data = std::fs::read(file).with_context(|| format!("cannot read {}", file.display()))?;
    let stem = name.map(String::from).or_else(|| file.file_stem().and_then(|s| s.to_str()).map(String::from)).unwrap_or_default();
    let c = doc::convert_pdf(&data, &stem, &doc::Limits::default())?;
    Ok((c, doc::safe_stem(&stem)))
}

fn summary(status: &str, c: &doc::Converted, extra: &[(&str, Value)]) -> Value {
    let mut m = Map::new();
    m.insert("status".into(), json!(status));
    m.insert("pages".into(), json!(c.pages));
    m.insert("bits".into(), json!({"fit": c.fit_bits, "zoom": c.zoom_bits}));
    m.insert("parts".into(), json!(c.parts.iter().map(|p| json!({"name": p.name, "first_page": p.first, "last_page": p.last, "size": p.bytes.len()})).collect::<Vec<_>>()));
    m.insert("bytes".into(), json!(c.parts.iter().map(|p| p.bytes.len()).sum::<usize>()));
    for (k, v) in extra {
        m.insert((*k).into(), v.clone());
    }
    Value::Object(m)
}

/// Convert a PDF and put its parts in /Docs on the calculator. Never deletes unless `remove_old`:
/// without it, a full calculator gets `status: needs_space` listing what would be removed
/// (documents solvr-link sent earlier, oldest first). With it those are backed up to the PC first.
pub fn send_doc(lib: &Path, dev: &dyn Device, file: &Path, name: Option<&str>, remove_old: bool, by: &str) -> Result<Value> {
    let (c, _) = convert(file, name)?;
    let total: u64 = c.parts.iter().map(|p| p.bytes.len() as u64).sum();
    let existing = dev.list("/").unwrap_or_default();
    if !existing.iter().any(|e| e.is_dir && e.name == storage::DOCS_DIR[1..]) {
        dev.mkdir(storage::DOCS_DIR)?;
    }
    let there = dev.list(storage::DOCS_DIR)?;
    if let Some(p) = c.parts.iter().find(|p| there.iter().any(|e| e.name == p.name)) {
        bail!("{}/{} is already on the calculator (pick another --name, or remove it first)", storage::DOCS_DIR, p.name);
    }
    let free = dev.info()?.free;
    let need = total + storage::RESERVE;
    let mut removed = vec![];
    if free < need {
        let (victims, enough) = storage::removable_docs(lib, dev, need - free)?;
        let list: Vec<Value> = victims.iter().map(|s| json!({"path": s.path, "size": s.size, "sent": s.date})).collect();
        if !remove_old || !enough {
            return Ok(summary(
                "needs_space",
                &c,
                &[("free", json!(free)), ("needed", json!(need)), ("would_remove", json!(list)), ("enough_if_removed", json!(enough))],
            ));
        }
        let dir = lib.join("removed").join(log::now().replace(|ch: char| !ch.is_ascii_alphanumeric(), "_"));
        std::fs::create_dir_all(&dir)?;
        for s in &victims {
            std::fs::write(dir.join(&s.name), dev.download(&s.path)?)?; // backed up before it goes
            dev.delete(&s.path)?;
            storage::forget_sent(lib, &s.path)?;
            log::write(lib, by, "remove", &format!("{} (backup {})", s.path, dir.display()))?;
            removed.push(json!(s.path));
        }
    }
    for p in &c.parts {
        let path = format!("{}/{}", storage::DOCS_DIR, p.name);
        dev.upload(&path, &p.bytes)?;
        storage::record_sent(lib, &p.name, &path, p.bytes.len() as u64, by)?;
    }
    log::write(lib, by, "send-doc", &format!("{} ({} pages, {} parts, {total} bytes)", c.parts[0].name, c.pages, c.parts.len()))?;
    Ok(summary("sent", &c, &[("removed", json!(removed))]))
}

pub fn sent(lib: &Path) -> Result<Value> {
    Ok(json!({"sent": storage::list_sent(lib)?}))
}

pub fn install(lib: &Path, dev: &dyn Device, file: &Path, by: &str) -> Result<Value> {
    let data = std::fs::read(file).with_context(|| format!("cannot read {}", file.display()))?;
    let r = update::install(dev, &data)?;
    log::write(lib, by, "install", &format!("{} -> {}", r.old_version.as_deref().unwrap_or("none"), r.new_version.as_deref().unwrap_or("?")))?;
    to(r)
}

fn installed(dev: &dyn Device) -> Option<String> {
    dev.download(state::PATH).ok().and_then(|b| update::version_of(&b))
}

/// Compare the calculator's build with the latest release. Sets link.update when newer.
pub fn check_update(lib: &Path, dev: &dyn Device, by: &str) -> Result<Value> {
    let rel = update::latest(REPO)?;
    let inst = installed(dev);
    let newer = inst.as_deref().map_or(true, |i| update::is_newer(i, &rel.version));
    if newer {
        let mut f = Map::new();
        f.insert("update".into(), json!(rel.version));
        state::set_link(dev, f)?;
    }
    log::write(lib, by, "update-check", &format!("installed {} latest {} newer {newer}", inst.as_deref().unwrap_or("none"), rel.version))?;
    Ok(json!({"installed": inst, "latest": rel.version, "newer": newer, "notes": rel.notes}))
}

/// Download the latest release and install it (state carried over). No-op when not newer.
pub fn install_update(lib: &Path, dev: &dyn Device, by: &str) -> Result<Value> {
    let rel = update::latest(REPO)?;
    let inst = installed(dev);
    if inst.as_deref().map_or(false, |i| !update::is_newer(i, &rel.version)) {
        return Ok(json!({"installed": inst, "latest": rel.version, "newer": false, "action": "up-to-date"}));
    }
    let r = update::install(dev, &update::download(&rel)?)?;
    log::write(lib, by, "update", &format!("{} -> {}", inst.as_deref().unwrap_or("none"), rel.version))?;
    Ok(json!({"installed": inst, "latest": rel.version, "newer": true, "action": "installed", "report": r}))
}

pub fn read_log(lib: &Path, n: usize) -> Result<Value> {
    Ok(json!({"lines": log::read(lib, n)?}))
}

pub fn about() -> Value {
    json!({
        "name": "solvr-link",
        "version": env!("CARGO_PKG_VERSION"),
        "author": "James Thiessen (TheGeneral4757)",
        "copyright": "(c) 2026 James Thiessen. GPL-3.0. No warranty.",
        "disclaimer": "Not affiliated with Texas Instruments. TI-Nspire is a trademark of Texas Instruments.",
        "repo": "github.com/TheGeneral4757/solvr",
    })
}

pub fn about_text() -> String {
    let a = about();
    let s = |k: &str| a[k].as_str().unwrap().to_string();
    format!("solvr-link {}\nBy {}\n{}\n{}\n{}", s("version"), s("author"), s("copyright"), s("disclaimer"), s("repo"))
}

pub fn credits() -> Value {
    let mut v: Vec<Value> = CREDITS
        .lines()
        .filter_map(|l| {
            let mut p = l.split('\t');
            Some(json!({"name": p.next()?, "version": p.next()?, "license": p.next()?}))
        })
        .collect();
    v.push(json!({"name": "Luna", "version": null, "license": "MPL-1.1",
        "note": "TIMLP format work by Olivier Armand, used as a format reference"}));
    json!({"credits": v})
}


/// Notes library folder: `--notes`, else `$SOLVR_NOTES`, else `<lib>/notes`.
pub fn notes_dir(lib: &Path, flag: Option<&Path>) -> PathBuf {
    flag.map(PathBuf::from).or_else(|| std::env::var_os("SOLVR_NOTES").map(PathBuf::from)).unwrap_or_else(|| lib.join("notes"))
}

/// Pull quick notes into the library, then write the library onto the calculator.
pub fn notes_sync(lib: &Path, dir: &Path, dev: &dyn Device, by: &str) -> Result<Value> {
    let r = notes::sync(dev, dir)?;
    log::write(lib, by, "notes-sync", &format!("sent {} pulled {}", r["sent"], r["pulled"].as_array().map_or(0, |a| a.len())))?;
    Ok(r)
}

/// Notes on the calculator, or (`library`, or no calculator given) in the library folder.
pub fn notes_list(dir: &Path, dev: Option<&dyn Device>, library: bool) -> Result<Value> {
    match dev {
        Some(d) if !library => notes::list_calc(d),
        _ => notes::list_library(dir),
    }
}

/// Write a new note into the library; with a calculator, sync it right away.
#[allow(clippy::too_many_arguments)]
pub fn notes_add(lib: &Path, dir: &Path, dev: Option<&dyn Device>, folder: &str, title: &str, body: &str, pinned: bool, sheet: bool, by: &str) -> Result<Value> {
    let id = notes::add(dir, folder, title, body, pinned, sheet)?;
    log::write(lib, by, "notes-add", &id)?;
    let sync = match dev {
        Some(d) => Some(notes_sync(lib, dir, d, by)?),
        None => None,
    };
    Ok(json!({"id": id, "synced": sync.is_some(), "sync": sync}))
}

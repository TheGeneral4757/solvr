//! Notes: a folder of plain Markdown (the PC copy is the master) <-> `notes.list` in the calculator's saved state.
//! Layout of the saved data: docs/state.md. The caps below match `src/notes.lua`.

use crate::{state, storage, usb::Device, Result};
use anyhow::{bail, Context};
use serde_json::{json, Map, Value};
use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

pub const FOLDERS: [&str; 5] = ["math", "science", "earth", "computer", "other"];
pub const MAX_NOTES: usize = 80;
pub const MAX_BODY: usize = 3000;
pub const MAX_TOTAL: usize = 60000;
pub const MAX_TITLE: usize = 60;
const MAX_ID: usize = 64;

#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct Note {
    /// Path in the library without `.md` ("math/quadratics"), or the calculator's own id for a quick note.
    pub id: String,
    pub folder: String,
    pub title: String,
    pub body: String,
    /// A formula sheet (lines that link to solvers).
    pub sheet: bool,
    pub pinned: bool,
    /// A quick note typed on the calculator that is not in the library yet.
    pub unsynced: bool,
}

/// Folder a library directory name belongs to ("other" when unknown).
pub fn folder_of(dir: &str) -> &'static str {
    match dir.to_lowercase().as_str() {
        "math" | "maths" | "algebra" => "math",
        "science" | "chem" | "chemistry" | "bio" | "biology" | "physics" => "science",
        "earth" => "earth",
        "computer" | "computers" | "cs" => "computer",
        _ => "other",
    }
}

/// Link rewrite for the calculator: images go, `[[wiki]]` and web links keep their text, `solvr:` links stay.
fn rewrite_links(s: &str) -> String {
    let mut out = String::new();
    let mut rest = s;
    while let Some(i) = rest.find('[') {
        let bang = rest[..i].ends_with('!');
        let before = if bang { &rest[..i - 1] } else { &rest[..i] };
        out.push_str(before);
        let tail = &rest[i..];
        if let Some(w) = tail.strip_prefix("[[") {
            if let Some(j) = w.find("]]") {
                let inner = &w[..j];
                out.push_str(inner.rsplit('|').next().unwrap_or(inner));
                rest = &w[j + 2..];
                continue;
            }
        }
        let parsed = tail.find("](").and_then(|j| {
            let label = &tail[1..j];
            let after = &tail[j + 2..];
            (!label.contains('\n') && !label.contains('[')).then_some(())?;
            let k = after.find(')')?;
            (!after[..k].contains('\n')).then_some((label, &after[..k], &after[k + 1..]))
        });
        match parsed {
            Some((label, url, next)) => {
                if bang {
                } else if url.starts_with("solvr:") {
                    out.push_str(&format!("[{label}]({url})"));
                } else {
                    out.push_str(label);
                }
                rest = next;
            }
            None => {
                if bang {
                    out.push('!');
                }
                out.push('[');
                rest = &tail[1..];
            }
        }
    }
    out.push_str(rest);
    out
}

/// Markdown body -> what the calculator draws: LF endings, no images or web links, tabs as spaces, short blank runs.
pub fn clean_body(md: &str) -> String {
    let text = rewrite_links(&md.replace("\r\n", "\n").replace('\r', "\n"));
    let mut lines: Vec<String> = Vec::new();
    for l in text.lines() {
        let l = l.trim_end().replace('\t', "  ");
        let l = l.strip_prefix("> ").map(str::to_string).unwrap_or(l);
        if l.is_empty() && lines.last().map_or(true, |p| p.is_empty()) {
            continue;
        }
        lines.push(l);
    }
    lines.join("\n").trim().to_string()
}

fn front_matter(text: &str) -> (Vec<(String, String)>, &str) {
    let t = text.strip_prefix('\u{feff}').unwrap_or(text);
    let Some(rest) = t.strip_prefix("---\n").or_else(|| t.strip_prefix("---\r\n")) else { return (vec![], t) };
    let mut pos = 0;
    let mut kv = vec![];
    for line in rest.split_inclusive('\n') {
        pos += line.len();
        let l = line.trim_end();
        if l == "---" {
            return (kv, &rest[pos..]);
        }
        if let Some((k, v)) = l.split_once(':') {
            kv.push((k.trim().to_lowercase(), v.trim().trim_matches(|c| c == '"' || c == '\'').to_string()));
        }
    }
    (vec![], t) // never closed: not front matter
}

/// One Markdown file -> note. `id` is the library path without `.md`; `stem` is the file name without it.
pub fn parse_md(id: &str, folder: &str, stem: &str, text: &str) -> Note {
    let (kv, body) = front_matter(text);
    let get = |k: &str| kv.iter().find(|(a, _)| a == k).map(|(_, v)| v.as_str());
    let mut body = clean_body(body);
    let mut title = get("title").map(str::to_string);
    if title.is_none() {
        if let Some(h) = body.lines().next().and_then(|l| l.strip_prefix("# ")) {
            title = Some(h.trim().to_string());
            body = body.lines().skip(1).collect::<Vec<_>>().join("\n").trim().to_string();
        }
    }
    let title = title.filter(|t| !t.is_empty()).unwrap_or_else(|| stem.replace(['-', '_'], " "));
    Note {
        id: id.into(),
        folder: folder.into(),
        title,
        body,
        sheet: matches!(get("kind"), Some("formulas" | "sheet" | "f")),
        pinned: matches!(get("pinned"), Some("true" | "yes" | "1")),
        unsynced: false,
    }
}

pub fn to_md(n: &Note) -> String {
    let mut s = format!("---\ntitle: {}\n", n.title.replace('\n', " "));
    if n.sheet {
        s.push_str("kind: formulas\n");
    }
    if n.pinned {
        s.push_str("pinned: true\n");
    }
    s.push_str("---\n\n");
    s.push_str(&n.body);
    s.push('\n');
    s
}

pub fn to_state(n: &Note) -> Value {
    let mut m = Map::new();
    m.insert("id".into(), json!(n.id));
    m.insert("f".into(), json!(n.folder));
    m.insert("t".into(), json!(n.title));
    m.insert("b".into(), json!(n.body));
    if n.sheet {
        m.insert("k".into(), json!("f"));
    }
    if n.pinned {
        m.insert("p".into(), json!(true));
    }
    if n.unsynced {
        m.insert("u".into(), json!(true));
    }
    Value::Object(m)
}

pub fn from_state(v: &Value) -> Option<Note> {
    let s = |k: &str| v[k].as_str().map(String::from);
    Some(Note {
        id: s("id")?,
        folder: s("f").filter(|f| FOLDERS.contains(&f.as_str())).unwrap_or_else(|| "other".into()),
        title: s("t")?,
        body: s("b").unwrap_or_default(),
        sheet: v["k"] == "f",
        pinned: v["p"] == true,
        unsynced: v["u"] == true,
    })
}

/// The notes in a saved state (empty when there are none).
pub fn from_state_all(st: Option<&Value>) -> Vec<Note> {
    st.and_then(|s| s["notes"]["list"].as_array()).map_or(vec![], |a| a.iter().filter_map(from_state).collect())
}

fn walk(dir: &Path, rel: &str, out: &mut Vec<(String, PathBuf)>) -> Result<()> {
    let mut ents: Vec<_> = std::fs::read_dir(dir).with_context(|| format!("cannot read {}", dir.display()))?.filter_map(|e| e.ok()).collect();
    ents.sort_by_key(|e| e.file_name());
    for e in ents {
        let name = e.file_name().to_string_lossy().into_owned();
        if name.starts_with('.') {
            continue;
        }
        let path = e.path();
        if path.is_dir() {
            walk(&path, &format!("{rel}{name}/"), out)?;
        } else if let Some(stem) = name.strip_suffix(".md") {
            out.push((format!("{rel}{stem}"), path));
        }
    }
    Ok(())
}

/// Every `.md` file under `dir` (hidden files and folders skipped). A missing folder is an empty library.
pub fn load_library(dir: &Path) -> Result<Vec<Note>> {
    if !dir.exists() {
        return Ok(vec![]);
    }
    let mut files = vec![];
    walk(dir, "", &mut files)?;
    let mut notes = vec![];
    for (id, path) in files {
        let text = std::fs::read_to_string(&path).with_context(|| format!("cannot read {}", path.display()))?;
        let folder = if id.contains('/') { folder_of(id.split('/').next().unwrap()) } else { "other" };
        let stem = id.rsplit('/').next().unwrap();
        notes.push(parse_md(&id, folder, stem, &text));
    }
    Ok(notes)
}

/// Quick notes typed on the calculator -> `<dir>/<folder>/<id>.md`. Returns the ids written. Never overwrites.
pub fn pull(dir: &Path, calc: &[Note]) -> Result<Vec<String>> {
    let mut done = vec![];
    for n in calc.iter().filter(|n| n.unsynced) {
        let safe: String = n.id.chars().filter(|c| c.is_ascii_alphanumeric() || *c == '-' || *c == '_').collect();
        if safe.is_empty() {
            continue;
        }
        let path = dir.join(&n.folder).join(format!("{safe}.md"));
        if !path.exists() {
            std::fs::create_dir_all(path.parent().unwrap())?;
            std::fs::write(&path, to_md(&Note { unsynced: false, ..n.clone() }))?;
        }
        done.push(format!("{}/{safe}", n.folder));
    }
    Ok(done)
}

/// Library notes -> what goes on the calculator, within the caps. A calculator pin is kept (pins are the union).
/// Notes that do not fit are returned in the second list with the reason; nothing is truncated.
pub fn build(lib: Vec<Note>, calc_pins: &BTreeSet<String>) -> (Vec<Note>, Vec<(String, String)>) {
    let (mut out, mut skipped, mut total) = (vec![], vec![], 0);
    let mut lib = lib;
    lib.sort_by(|a, b| b.pinned.cmp(&a.pinned).then(a.id.cmp(&b.id))); // pinned first when space runs out
    for mut n in lib {
        n.pinned |= calc_pins.contains(&n.id);
        n.title = n.title.chars().take(MAX_TITLE).collect();
        let why = if n.id.len() > MAX_ID {
            Some(format!("id longer than {MAX_ID} characters"))
        } else if n.body.len() > MAX_BODY {
            Some(format!("{} bytes, the limit is {MAX_BODY}", n.body.len()))
        } else if out.len() >= MAX_NOTES {
            Some(format!("the calculator holds {MAX_NOTES} notes"))
        } else if total + n.body.len() > MAX_TOTAL {
            Some(format!("the calculator holds {MAX_TOTAL} bytes of note text"))
        } else {
            None
        };
        match why {
            Some(w) => skipped.push((n.id, w)),
            None => {
                total += n.body.len();
                out.push(n);
            }
        }
    }
    out.sort_by(|a, b| a.id.cmp(&b.id));
    (out, skipped)
}

fn summary(n: &Note) -> Value {
    json!({"id": n.id, "folder": n.folder, "title": n.title, "pinned": n.pinned, "unsynced": n.unsynced, "sheet": n.sheet, "bytes": n.body.len()})
}

/// Pull quick notes into the library, then write the library onto the calculator.
pub fn sync(dev: &dyn Device, dir: &Path) -> Result<Value> {
    let st = state::read(dev)?;
    let calc = from_state_all(st.as_ref());
    let pulled = pull(dir, &calc)?;
    let pins: BTreeSet<String> = calc.iter().filter(|n| n.pinned && !n.unsynced).map(|n| n.id.clone()).collect();
    let (built, skipped) = build(load_library(dir)?, &pins);
    let list: Vec<Value> = built.iter().map(to_state).collect();
    let bytes = serde_json::to_string(&list)?.len() as u64;
    state::modify(dev, |st| {
        storage::check_room(dev, bytes)?;
        st.insert("notes".into(), json!({ "list": list }));
        Ok(())
    })?;
    Ok(json!({"sent": built.len(), "bytes": bytes, "pulled": pulled,
        "skipped": skipped.iter().map(|(i, w)| json!({"id": i, "why": w})).collect::<Vec<_>>()}))
}

/// Notes on the calculator (no bodies).
pub fn list_calc(dev: &dyn Device) -> Result<Value> {
    let st = state::read(dev)?;
    Ok(json!({"source": "calculator", "notes": from_state_all(st.as_ref()).iter().map(summary).collect::<Vec<_>>()}))
}

/// Notes in the library folder (no bodies).
pub fn list_library(dir: &Path) -> Result<Value> {
    Ok(json!({"source": "library", "dir": dir, "notes": load_library(dir)?.iter().map(summary).collect::<Vec<_>>()}))
}

fn slug(title: &str) -> String {
    let s: String = title.to_lowercase().chars().map(|c| if c.is_ascii_alphanumeric() { c } else { '-' }).collect();
    let s = s.split('-').filter(|p| !p.is_empty()).collect::<Vec<_>>().join("-");
    if s.is_empty() { "note".into() } else { s.chars().take(40).collect() }
}

/// Write a new note into the library (`<dir>/<folder>/<slug>.md`). Refuses to overwrite. Returns the note id.
pub fn add(dir: &Path, folder: &str, title: &str, body: &str, pinned: bool, sheet: bool) -> Result<String> {
    if !FOLDERS.contains(&folder) {
        bail!("folder must be one of {}", FOLDERS.join(", "));
    }
    if title.trim().is_empty() {
        bail!("a note needs a title");
    }
    let body = clean_body(body);
    if body.len() > MAX_BODY {
        bail!("note text is {} bytes, the calculator holds {MAX_BODY} per note", body.len());
    }
    let id = format!("{folder}/{}", slug(title));
    let path = dir.join(format!("{id}.md"));
    if path.exists() {
        bail!("{} already exists in the library", path.display());
    }
    std::fs::create_dir_all(path.parent().unwrap())?;
    let note = Note { id: id.clone(), folder: folder.into(), title: title.trim().into(), body, sheet, pinned, unsynced: false };
    std::fs::write(&path, to_md(&note))?;
    Ok(id)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn markdown_to_note() {
        let md = "---\ntitle: \"Quadratics\"\npinned: true\n---\n# Heading\n\n- **bold** and [web](https://x.org)\n- ![img](a.png)[[Other note|alias]] [Solve](solvr:quadratic)\n\n\n\n1. one\r\n";
        let n = parse_md("math/quad", "math", "quad", md);
        assert_eq!((n.title.as_str(), n.pinned, n.sheet), ("Quadratics", true, false));
        assert_eq!(n.body, "# Heading\n\n- **bold** and web\n- alias [Solve](solvr:quadratic)\n\n1. one");
    }

    #[test]
    fn title_from_heading_or_file_name() {
        let n = parse_md("a/b", "other", "my-note", "# First\n\ntext");
        assert_eq!((n.title.as_str(), n.body.as_str()), ("First", "text"));
        assert_eq!(parse_md("x", "other", "my_note-two", "text").title, "my note two");
        let s = parse_md("x", "math", "x", "---\nkind: formulas\n---\n- [Vertex](solvr:vertex)");
        assert!(s.sheet);
        assert_eq!(parse_md("x", "math", "x", "---\nnever closed\ntext").body, "---\nnever closed\ntext");
    }

    #[test]
    fn state_round_trip() {
        let n = Note { id: "math/q".into(), folder: "math".into(), title: "T".into(), body: "b\nc".into(), sheet: true, pinned: true, unsynced: false };
        assert_eq!(from_state(&to_state(&n)), Some(n));
        let st = json!({"notes": {"list": [{"id": "q1", "f": "bogus", "t": "x", "u": true}, {"t": "no id"}]}});
        let v = from_state_all(Some(&st));
        assert_eq!((v.len(), v[0].folder.as_str(), v[0].unsynced), (1, "other", true));
        assert!(from_state_all(None).is_empty());
    }

    #[test]
    fn library_and_capture_round_trip() {
        let t = tempfile::tempdir().unwrap();
        let d = t.path();
        std::fs::create_dir_all(d.join("Chemistry")).unwrap();
        std::fs::create_dir_all(d.join(".obsidian")).unwrap();
        std::fs::write(d.join("Chemistry/moles.md"), "# Moles\n\n- n = m / M").unwrap();
        std::fs::write(d.join(".obsidian/x.md"), "hidden").unwrap();
        std::fs::write(d.join("loose.md"), "just text").unwrap();
        let lib = load_library(d).unwrap();
        assert_eq!(lib.iter().map(|n| (n.id.as_str(), n.folder.as_str())).collect::<Vec<_>>(), vec![("Chemistry/moles", "science"), ("loose", "other")]);
        // a quick note typed on the calc comes back as a file, and loads as a normal note
        let q = Note { id: "q1700-2".into(), folder: "math".into(), title: "check ch 5".into(), body: "check ch 5 homework".into(), sheet: false, pinned: true, unsynced: true };
        assert_eq!(pull(d, &[q.clone()]).unwrap(), vec!["math/q1700-2"]);
        std::fs::write(d.join("math/q1700-2.md"), "edited on the PC").unwrap();
        pull(d, &[q]).unwrap(); // never overwrites
        assert_eq!(std::fs::read_to_string(d.join("math/q1700-2.md")).unwrap(), "edited on the PC");
        let again = load_library(d).unwrap();
        assert!(again.iter().any(|n| n.id == "math/q1700-2" && n.body == "edited on the PC"));
    }

    #[test]
    fn capture_markdown_keeps_text_and_pin() {
        let q = Note { id: "q1".into(), folder: "other".into(), title: "buy paper".into(), body: "buy paper".into(), sheet: false, pinned: true, unsynced: true };
        let n = parse_md("other/q1", "other", "q1", &to_md(&q));
        assert_eq!((n.title.as_str(), n.body.as_str(), n.pinned, n.unsynced), ("buy paper", "buy paper", true, false));
    }

    #[test]
    fn caps_skip_never_truncate() {
        let mk = |id: &str, len: usize, pinned: bool| Note { id: id.into(), folder: "math".into(), title: id.into(), body: "x".repeat(len), sheet: false, pinned, unsynced: false };
        let (out, skipped) = build(vec![mk("big", MAX_BODY + 1, false), mk("a", 10, false), mk("b", 10, true)], &["a".to_string()].into());
        assert_eq!(out.iter().map(|n| (n.id.as_str(), n.pinned)).collect::<Vec<_>>(), vec![("a", true), ("b", true)]);
        assert_eq!(skipped.len(), 1);
        let many: Vec<Note> = (0..MAX_NOTES + 5).map(|i| mk(&format!("n{i:03}"), 1, false)).collect();
        let (out, skipped) = build(many, &BTreeSet::new());
        assert_eq!((out.len(), skipped.len()), (MAX_NOTES, 5));
        let heavy: Vec<Note> = (0..30).map(|i| mk(&format!("h{i:02}"), 2900, false)).collect();
        let (out, _) = build(heavy, &BTreeSet::new());
        assert!(out.iter().map(|n| n.body.len()).sum::<usize>() <= MAX_TOTAL);
    }

    #[test]
    fn add_refuses_overwrite() {
        let t = tempfile::tempdir().unwrap();
        assert_eq!(add(t.path(), "math", "The Quadratic Formula!", "x = ...", false, false).unwrap(), "math/the-quadratic-formula");
        assert!(add(t.path(), "math", "The Quadratic Formula!", "x", false, false).is_err());
        assert!(add(t.path(), "art", "x", "x", false, false).is_err());
        assert_eq!(load_library(t.path()).unwrap()[0].title, "The Quadratic Formula!");
    }
}

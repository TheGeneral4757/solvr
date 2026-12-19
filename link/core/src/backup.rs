//! Backups of the calculator's `/Solvr.tns` into `lib/backups/YYYY-MM-DD_HHMM/` (+ `latest/`).

use crate::{log, state, tns, usb::Device, Result};
use anyhow::{bail, Context};
use serde::Serialize;
use serde_json::{json, Map};
use std::path::{Path, PathBuf};

#[derive(Debug, Clone, Serialize)]
pub struct BackupInfo {
    /// Dated folder name (the existing latest one when nothing changed).
    pub name: String,
    pub bytes: u64,
    /// False when the bytes equalled the latest backup and no dated copy was made.
    pub created: bool,
    pub has_state: bool,
}

fn root(lib: &Path) -> PathBuf {
    lib.join("backups")
}

/// Save `bytes` (just downloaded) as a dated copy unless identical to latest.
fn save(lib: &Path, bytes: &[u8]) -> Result<BackupInfo> {
    let latest = root(lib).join("latest");
    let st = tns::read_state(bytes)?;
    let same = std::fs::read(latest.join("Solvr.tns")).map_or(false, |b| b == bytes);
    let name = std::fs::read_to_string(latest.join("name")).unwrap_or_default();
    if same && !name.is_empty() {
        return Ok(BackupInfo { name, bytes: bytes.len() as u64, created: false, has_state: st.is_some() });
    }
    let name = chrono::Local::now().format("%Y-%m-%d_%H%M").to_string();
    for dir in [root(lib).join(&name), latest] {
        std::fs::create_dir_all(&dir)?;
        std::fs::write(dir.join("Solvr.tns"), bytes)?;
        let sj = dir.join("state.json");
        match &st {
            Some(s) => std::fs::write(&sj, serde_json::to_string_pretty(s)?)?,
            None => {
                let _ = std::fs::remove_file(&sj);
            }
        }
    }
    std::fs::write(root(lib).join("latest/name"), &name)?;
    Ok(BackupInfo { name, bytes: bytes.len() as u64, created: true, has_state: st.is_some() })
}

/// Back up, then sync the link fields (lastBackup, synced, free, total) onto the calculator.
pub fn run(lib: &Path, dev: &dyn Device, by: &str) -> Result<BackupInfo> {
    let info = save(lib, &dev.download(state::PATH)?)?;
    if !info.created {
        // Nothing changed on the calc: no write, so lastBackup keeps the time of the last real backup.
        log::write(lib, by, "backup", &format!("unchanged since {}", info.name))?;
        return Ok(info);
    }
    let now = log::now();
    let d = dev.info()?;
    let mut f = Map::new();
    f.insert("lastBackup".into(), json!(now));
    f.insert("synced".into(), json!(now));
    f.insert("free".into(), json!(d.free));
    f.insert("total".into(), json!(d.total));
    state::set_link(dev, f)?;
    // Compare the next run against the synced file, not the pre-sync one, or every run looks changed.
    let synced = dev.download(state::PATH)?;
    if let Some(s) = tns::read_state(&synced)? {
        std::fs::write(root(lib).join("latest/state.json"), serde_json::to_string_pretty(&s)?)?;
    }
    std::fs::write(root(lib).join("latest/Solvr.tns"), synced)?;
    log::write(lib, by, "backup", &format!("saved {} ({} bytes)", info.name, info.bytes))?;
    Ok(info)
}

/// Dated backup folder names, oldest first.
pub fn list(lib: &Path) -> Result<Vec<String>> {
    let Ok(rd) = std::fs::read_dir(root(lib)) else { return Ok(vec![]) };
    let mut v: Vec<String> = rd
        .filter_map(|e| e.ok())
        .filter(|e| e.path().join("Solvr.tns").is_file() && e.file_name() != "latest")
        .map(|e| e.file_name().to_string_lossy().into_owned())
        .collect();
    v.sort();
    Ok(v)
}

/// Put backup `which` (a name from `list`, or "latest") back on the calculator.
/// The current calculator copy is saved as a new backup first.
pub fn restore(lib: &Path, dev: &dyn Device, which: &str, by: &str) -> Result<()> {
    let src = root(lib).join(which).join("Solvr.tns");
    if which.contains(['/', '\\']) || which.starts_with('.') {
        bail!("bad backup name: {which}");
    }
    let data = std::fs::read(&src).with_context(|| format!("no such backup: {which}"))?;
    tns::parse(&data).context("backup is not a valid Solvr.tns")?;
    if let Ok(cur) = dev.download(state::PATH) {
        save(lib, &cur)?;
    }
    dev.upload(state::PATH, &data)?;
    log::write(lib, by, "restore", which)
}

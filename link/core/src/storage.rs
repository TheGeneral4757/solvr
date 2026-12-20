//! Free-space check and the list of files solvr-link sent (`lib/sent.json`).

use crate::{usb::Device, Result};
use anyhow::{bail, Context};
use serde::{Deserialize, Serialize};
use std::path::Path;

/// Free space always left on the calculator.
pub const RESERVE: u64 = 2 * 1024 * 1024;
const SENT: &str = "sent.json";

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Sent {
    pub name: String,
    /// Path on the calculator.
    pub path: String,
    pub size: u64,
    pub date: String,
    /// "james" or "claude"
    pub by: String,
}

/// Fails unless `bytes` fit and `RESERVE` is still left afterwards.
pub fn check_room(dev: &dyn Device, bytes: u64) -> Result<()> {
    let free = dev.info()?.free;
    if free < bytes.saturating_add(RESERVE) {
        bail!("not enough room on the calculator: {bytes} bytes needed plus a {RESERVE} byte reserve, {free} free");
    }
    Ok(())
}

pub fn list_sent(lib: &Path) -> Result<Vec<Sent>> {
    match std::fs::read_to_string(lib.join(SENT)) {
        Ok(s) => serde_json::from_str(&s).with_context(|| format!("bad {SENT}")),
        Err(_) => Ok(vec![]),
    }
}

/// Adds an entry (dated now) and returns it.
pub fn record_sent(lib: &Path, name: &str, path: &str, size: u64, by: &str) -> Result<Sent> {
    let mut v = list_sent(lib)?;
    let e = Sent { name: name.into(), path: path.into(), size, date: crate::log::now(), by: by.into() };
    v.push(e.clone());
    std::fs::create_dir_all(lib)?;
    std::fs::write(lib.join(SENT), serde_json::to_string_pretty(&v)?)?;
    Ok(e)
}

/// Where converted documents go on the calculator.
pub const DOCS_DIR: &str = "/Docs";

/// Documents solvr-link sent earlier that are still on the calculator, oldest first, enough of
/// them to free `deficit` bytes. The bool says whether they are enough.
pub fn removable_docs(lib: &Path, dev: &dyn Device, deficit: u64) -> Result<(Vec<Sent>, bool)> {
    let on_calc = dev.list(DOCS_DIR).unwrap_or_default();
    let (mut out, mut freed) = (vec![], 0u64);
    for s in list_sent(lib)? {
        if freed >= deficit {
            break;
        }
        let in_docs = s.path.strip_prefix(DOCS_DIR).and_then(|r| r.strip_prefix('/'));
        if let Some(e) = in_docs.and_then(|n| on_calc.iter().find(|e| e.name == n)) {
            freed += e.size;
            out.push(Sent { size: e.size, ..s });
        }
    }
    Ok((out, freed >= deficit))
}

/// Drop a path from the sent list (after it was removed from the calculator).
pub fn forget_sent(lib: &Path, path: &str) -> Result<()> {
    let v: Vec<Sent> = list_sent(lib)?.into_iter().filter(|s| s.path != path).collect();
    std::fs::write(lib.join(SENT), serde_json::to_string_pretty(&v)?)?;
    Ok(())
}

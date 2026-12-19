//! Append-only activity log: `lib/activity.log`, one line per action.

use crate::Result;
use std::io::Write;
use std::path::Path;

pub const FILE: &str = "activity.log";

/// Local time as `YYYY-MM-DD HH:MM`.
pub fn now() -> String {
    chrono::Local::now().format("%Y-%m-%d %H:%M").to_string()
}

/// `actor` is "james" or "claude".
pub fn write(lib: &Path, actor: &str, action: &str, detail: &str) -> Result<()> {
    std::fs::create_dir_all(lib)?;
    let line = format!("{}  {}  {}  {}", now(), actor, action, detail).replace('\n', " ");
    let mut f = std::fs::OpenOptions::new().create(true).append(true).open(lib.join(FILE))?;
    writeln!(f, "{}", line.trim_end())?;
    Ok(())
}

/// The last `last_n` lines, oldest first. Empty if there is no log yet.
pub fn read(lib: &Path, last_n: usize) -> Result<Vec<String>> {
    let Ok(s) = std::fs::read_to_string(lib.join(FILE)) else { return Ok(vec![]) };
    let v: Vec<String> = s.lines().map(String::from).collect();
    Ok(v[v.len().saturating_sub(last_n)..].to_vec())
}

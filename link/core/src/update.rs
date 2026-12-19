//! Carry-over install and GitHub release check. See PLAN-v3.md "Core jobs". Lane F.
//! The GitHub check is the only network code in solvr-link.

use crate::tns;
use crate::usb::Device;
use crate::Result;
use anyhow::{anyhow, bail, Context};
use serde::Serialize;

// shortcut: lane E's storage::check_room replaces this constant and the free-space math below.
const RESERVE: u64 = 2_000_000;
const APP: &str = "/Solvr.tns";
const BACKUP_DIR: &str = "/backup";
const BACKUP: &str = "/backup/Solvr.tns";

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct InstallReport {
    pub old_version: Option<String>,
    pub new_version: Option<String>,
    pub state_carried: bool,
    pub old_bytes: u64,
    pub new_bytes: u64,
    pub backed_up: bool,
}

/// The build's `VERSION = "x.y.z"` from the script in Problem1.xml.
pub fn version_of(tns_bytes: &[u8]) -> Option<String> {
    let t = tns::parse(tns_bytes).ok()?;
    let x = tns::decode_part(t.part("Problem1.xml")?).ok()?;
    let s = String::from_utf8_lossy(&x);
    let rest = &s[s.find("VERSION = \"")? + 11..];
    Some(rest[..rest.find('"')?].to_string())
}

/// Install `new_tns` as /Solvr.tns, carrying the saved state of the old copy over.
/// The old copy goes to /backup/Solvr.tns first. Nothing is touched if there is no room.
pub fn install(dev: &dyn Device, new_tns: &[u8]) -> Result<InstallReport> {
    tns::parse(new_tns).context("new build is not a valid .tns")?;
    let root = dev.list("/")?;
    let old = if root.iter().any(|e| !e.is_dir && e.name == "Solvr.tns") { Some(dev.download(APP)?) } else { None };
    let old_len = old.as_ref().map_or(0, |o| o.len() as u64);
    let state = match &old {
        Some(o) => tns::read_state(o)?,
        None => None,
    };
    let mut payload = new_tns.to_vec();
    if let Some(mut s) = state.clone() {
        if let Some(l) = s.get_mut("link").and_then(|l| l.as_object_mut()) {
            l.remove("update");
        }
        payload = tns::write_state(new_tns, &s)?;
    }
    let want = match &state {
        Some(_) => tns::read_state(&payload)?,
        None => None,
    };

    let old_backup = if root.iter().any(|e| e.is_dir && e.name == "backup") {
        dev.list(BACKUP_DIR)?.iter().find(|e| e.name == "Solvr.tns").map_or(0, |e| e.size)
    } else {
        0
    };
    // worst case: old copy in /backup and the new one are both on the card before anything is freed
    let need = (old_len + payload.len() as u64 + RESERVE).saturating_sub(old_backup);
    let free = dev.info()?.free;
    if free < need {
        bail!("not enough room on the calculator: {need} bytes needed, {free} free");
    }

    if let Some(o) = &old {
        if old_backup == 0 && !root.iter().any(|e| e.is_dir && e.name == "backup") {
            dev.mkdir(BACKUP_DIR)?;
        }
        if old_backup > 0 {
            dev.delete(BACKUP)?;
        }
        dev.upload(BACKUP, o)?;
    }
    let rollback = |why: anyhow::Error| -> anyhow::Error {
        let r = match &old {
            Some(o) => dev.upload(APP, o),
            None => dev.delete(APP),
        };
        match r {
            Ok(()) => why.context("install failed, old build restored"),
            Err(e) => why.context(format!("install failed and the old build could not be restored: {e}")),
        }
    };
    if let Err(e) = dev.upload(APP, &payload) {
        return Err(rollback(e));
    }
    let back = match dev.download(APP) {
        Ok(b) => b,
        Err(e) => return Err(rollback(e)),
    };
    let got = tns::read_state(&back);
    if back != payload || got.as_ref().map_or(true, |g| *g != want) {
        return Err(rollback(anyhow!("calculator copy does not match what was sent")));
    }
    Ok(InstallReport {
        old_version: old.as_deref().and_then(version_of),
        new_version: version_of(new_tns),
        state_carried: state.is_some(),
        old_bytes: old_len,
        new_bytes: payload.len() as u64,
        backed_up: old.is_some(),
    })
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Release {
    pub tag: String,
    pub version: String,
    pub notes: String,
    pub tns_url: String,
}

fn token() -> Option<String> {
    std::env::var("GITHUB_TOKEN").ok().filter(|t| !t.is_empty())
}

fn get(url: &str, accept: &str) -> ureq::Request {
    let r = ureq::get(url).set("Accept", accept).set("User-Agent", "solvr-link");
    match token() {
        Some(t) => r.set("Authorization", &format!("Bearer {t}")),
        None => r,
    }
}

/// Latest release of `repo` ("owner/name") with its Solvr.tns asset.
pub fn latest(repo: &str) -> Result<Release> {
    let url = format!("https://api.github.com/repos/{repo}/releases/latest");
    let j: serde_json::Value = get(&url, "application/vnd.github+json")
        .call()
        .with_context(|| format!("GitHub release check failed for {repo}"))?
        .into_json()?;
    parse_release(&j, token().is_some())
}

fn parse_release(j: &serde_json::Value, authed: bool) -> Result<Release> {
    let s = |v: &serde_json::Value, k: &str| v.get(k).and_then(|x| x.as_str()).map(String::from);
    let tag = s(j, "tag_name").ok_or_else(|| anyhow!("release has no tag"))?;
    let asset = j["assets"]
        .as_array()
        .and_then(|a| a.iter().find(|a| s(a, "name").as_deref() == Some("Solvr.tns")))
        .ok_or_else(|| anyhow!("release {tag} has no Solvr.tns asset"))?;
    // a private repo's browser URL needs a login cookie; the API URL takes the token
    let tns_url = if authed { s(asset, "url") } else { s(asset, "browser_download_url") }
        .ok_or_else(|| anyhow!("asset has no download URL"))?;
    Ok(Release {
        version: tag.trim_start_matches('v').to_string(),
        notes: s(j, "body").unwrap_or_default(),
        tag,
        tns_url,
    })
}

pub fn download(release: &Release) -> Result<Vec<u8>> {
    let mut buf = Vec::new();
    std::io::Read::read_to_end(
        &mut get(&release.tns_url, "application/octet-stream").call().context("download of Solvr.tns failed")?.into_reader(),
        &mut buf,
    )?;
    tns::parse(&buf).context("downloaded file is not a valid .tns")?;
    Ok(buf)
}

fn semver(v: &str) -> Option<(u64, u64, u64)> {
    let mut p = v.trim().trim_start_matches('v').split(['.', '-', '+']).map(|n| n.parse::<u64>());
    Some((p.next()?.ok()?, p.next()?.ok()?, p.next()?.ok()?))
}

/// True when `latest` is a higher x.y.z than `installed` (a leading `v` is fine). Unparseable: false.
pub fn is_newer(installed: &str, latest: &str) -> bool {
    matches!((semver(installed), semver(latest)), (Some(a), Some(b)) if b > a)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn newer() {
        assert!(is_newer("2.1.0", "v3.0.0"));
        assert!(is_newer("v2.1.0", "2.1.1"));
        assert!(is_newer("2.9.0", "2.10.0"));
        assert!(!is_newer("2.1.0", "2.1.0"));
        assert!(!is_newer("3.0.0", "2.9.9"));
        assert!(!is_newer("2.1.0", "latest"));
        assert!(!is_newer("junk", "2.1.0"));
    }

    #[test]
    fn release_json() {
        let j = serde_json::json!({"tag_name":"v3.0.0","body":"hi","assets":[
            {"name":"other","url":"u0","browser_download_url":"b0"},
            {"name":"Solvr.tns","url":"api","browser_download_url":"web"}]});
        let r = parse_release(&j, false).unwrap();
        assert_eq!((r.version.as_str(), r.tns_url.as_str(), r.notes.as_str()), ("3.0.0", "web", "hi"));
        assert_eq!(parse_release(&j, true).unwrap().tns_url, "api");
        assert!(parse_release(&serde_json::json!({"tag_name":"v1","assets":[]}), false).is_err());
    }
}

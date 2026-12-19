use core_link::{backup, log, state, storage, usb::{Device, MockDevice}};
use serde_json::{json, Map};

fn calc() -> MockDevice {
    let d = MockDevice::default();
    let b = std::fs::read(concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/solvr-fresh.tns")).unwrap();
    d.upload("/Solvr.tns", &b).unwrap();
    d
}

#[test]
fn backup_sync_and_dedupe() {
    let (d, t) = (calc(), tempfile::tempdir().unwrap());
    let a = backup::run(t.path(), &d).unwrap();
    assert!(a.created && !a.has_state);
    let st = state::read(&d).unwrap().unwrap();
    assert_eq!(st["link"]["total"], 90_000_000);
    assert_eq!(st["link"]["lastBackup"].as_str().unwrap().len(), 16);
    assert!(st["link"]["free"].is_number() && st["link"]["synced"].is_string());
    // later runs see identical bytes unless the minute changed
    let b = backup::run(t.path(), &d).unwrap();
    assert!(b.has_state);
    backup::run(t.path(), &d).unwrap(); // free-space value settles after the file grew
    let b = backup::run(t.path(), &d).unwrap();
    let c = backup::run(t.path(), &d).unwrap();
    let same_minute = state::read(&d).unwrap().unwrap()["link"]["lastBackup"] == st["link"]["lastBackup"];
    if same_minute {
        assert!(!c.created);
        assert_eq!(c.name, b.name);
    }
    assert!(t.path().join("backups/latest/state.json").exists());
    assert!(backup::list(t.path()).unwrap().contains(&b.name));
    assert!(log::read(t.path(), 10).unwrap().iter().any(|l| l.contains("  backup  ")));
}

#[test]
fn restore_keeps_current() {
    let (d, t) = (calc(), tempfile::tempdir().unwrap());
    let orig = d.download("/Solvr.tns").unwrap();
    backup::run(t.path(), &d).unwrap();
    let name = backup::list(t.path()).unwrap()[0].clone();
    let mut m = Map::new();
    m.insert("update".into(), json!("9.9.9"));
    state::set_link(&d, m).unwrap();
    backup::restore(t.path(), &d, &name).unwrap();
    // the calc now holds the first backup's bytes (which is the post-fresh original)
    assert_eq!(d.download("/Solvr.tns").unwrap(), orig);
    assert!(backup::restore(t.path(), &d, "../x").is_err());
}

#[test]
fn inbox_caps_and_ids() {
    let d = calc();
    let id1 = state::add_inbox(&d, "note", "hi", "body", "claude").unwrap();
    let id2 = state::add_inbox(&d, "note", "hi2", "b", "james").unwrap();
    assert_ne!(id1, id2);
    let st = state::read(&d).unwrap().unwrap();
    assert_eq!(st["inbox"][0]["by"], "claude");
    assert_eq!(st["inbox"][0]["opened"], false);
    assert!(state::add_inbox(&d, "note", "t", &"x".repeat(4001), "james").is_err());
    for _ in 2..50 {
        state::add_inbox(&d, "note", "t", "", "james").unwrap();
    }
    let e = state::add_inbox(&d, "note", "t", "", "james").unwrap_err();
    assert!(e.to_string().contains("full"));
    assert_eq!(state::read(&d).unwrap().unwrap()["inbox"].as_array().unwrap().len(), 50);
}

#[test]
fn room_and_sent() {
    let d = MockDevice::new(10 * 1024 * 1024);
    assert!(storage::check_room(&d, 8 * 1024 * 1024).is_ok());
    assert!(storage::check_room(&d, 8 * 1024 * 1024 + 1).is_err());
    let t = tempfile::tempdir().unwrap();
    assert!(storage::list_sent(t.path()).unwrap().is_empty());
    storage::record_sent(t.path(), "a.tns", "/a.tns", 5, "claude").unwrap();
    let v = storage::list_sent(t.path()).unwrap();
    assert_eq!((v[0].name.as_str(), v[0].size, v[0].by.as_str()), ("a.tns", 5, "claude"));
}

#[test]
fn log_lines() {
    let t = tempfile::tempdir().unwrap();
    assert!(log::read(t.path(), 5).unwrap().is_empty());
    log::write(t.path(), "claude", "send", "a.tns").unwrap();
    log::write(t.path(), "james", "backup", "ok").unwrap();
    log::write(t.path(), "james", "x", "y").unwrap();
    let l = log::read(t.path(), 2).unwrap();
    assert_eq!(l.len(), 2);
    assert!(l[0].ends_with("  james  backup  ok"));
    assert_eq!(l[0].as_bytes()[4], b'-');
    assert_eq!(l[0][16..18].to_string(), "  ");
}

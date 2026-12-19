use core_link::tns;
use core_link::update::*;
use core_link::usb::{Device, MockDevice};
use serde_json::json;

fn fresh() -> Vec<u8> {
    std::fs::read(concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/solvr-fresh.tns")).unwrap()
}

fn rich() -> serde_json::Value {
    json!({"v":3,"hist":["x^2=4","2+2"],"settings":{"numbers":2,"explain":true},
           "memory":{"a":1.5},"forms":{"reg":{"grid":"1,2;2,4"}},"lastAnswer":"4",
           "link":{"update":"3.0.0","lastBackup":"2026-12-19 10:00"}})
}

#[test]
fn fresh_install_no_old_file() {
    let d = MockDevice::default();
    let r = install(&d, &fresh()).unwrap();
    assert!(!r.state_carried && !r.backed_up && r.old_bytes == 0);
    assert_eq!(d.download("/Solvr.tns").unwrap(), fresh());
    assert!(d.list("/").unwrap().iter().all(|e| e.name != "backup"));
}

#[test]
fn carries_state_and_backs_up() {
    let d = MockDevice::default();
    let old = tns::write_state(&fresh(), &rich()).unwrap();
    d.upload("/Solvr.tns", &old).unwrap();
    let r = install(&d, &fresh()).unwrap();
    assert!(r.state_carried && r.backed_up);
    let mut want = rich();
    want["link"].as_object_mut().unwrap().remove("update");
    assert_eq!(tns::read_state(&d.download("/Solvr.tns").unwrap()).unwrap().unwrap(), want);
    assert_eq!(d.download("/backup/Solvr.tns").unwrap(), old);
}

#[test]
fn second_install_replaces_backup() {
    let d = MockDevice::default();
    let old = tns::write_state(&fresh(), &rich()).unwrap();
    d.upload("/Solvr.tns", &old).unwrap();
    install(&d, &fresh()).unwrap();
    let mid = d.download("/Solvr.tns").unwrap();
    install(&d, &fresh()).unwrap();
    assert_eq!(d.download("/backup/Solvr.tns").unwrap(), mid);
}

#[test]
fn old_without_state_installs_as_is() {
    let d = MockDevice::default();
    d.upload("/Solvr.tns", &fresh()).unwrap();
    let r = install(&d, &fresh()).unwrap();
    assert!(!r.state_carried && r.backed_up);
    assert_eq!(d.download("/Solvr.tns").unwrap(), fresh());
}

#[test]
fn refuses_without_room_and_changes_nothing() {
    let old = tns::write_state(&fresh(), &rich()).unwrap();
    let d = MockDevice::new(old.len() as u64 + 1000);
    d.upload("/Solvr.tns", &old).unwrap();
    let e = install(&d, &fresh()).unwrap_err();
    assert!(e.to_string().contains("not enough room"), "{e}");
    assert_eq!(d.download("/Solvr.tns").unwrap(), old);
    assert!(d.list("/").unwrap().iter().all(|e| e.name != "backup"));
}

#[test]
fn rejects_garbage_build() {
    let d = MockDevice::default();
    assert!(install(&d, b"nope").is_err());
}

#[test]
fn reads_version() {
    let v = version_of(&fresh());
    assert!(v.map_or(true, |v| is_newer("0.0.0", &v)));
}

#[test]
#[ignore = "network"]
fn latest_release_live() {
    let r = latest("TheGeneral4757/solvr").unwrap();
    assert!(!r.tns_url.is_empty());
}

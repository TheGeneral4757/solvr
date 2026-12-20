use core_link::{notes, state, usb::{Device, MockDevice}};
use serde_json::json;

fn calc() -> MockDevice {
    let d = MockDevice::default();
    d.upload("/Solvr.tns", &std::fs::read(concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/solvr-fresh.tns")).unwrap()).unwrap();
    d
}

#[test]
fn sync_builds_state_and_pulls_quick_notes() {
    let (d, t) = (calc(), tempfile::tempdir().unwrap());
    let lib = t.path();
    std::fs::create_dir_all(lib.join("math")).unwrap();
    std::fs::write(lib.join("math/quad.md"), "---\ntitle: Quadratics\npinned: true\n---\n- [Solve](solvr:quadratic)").unwrap();
    std::fs::write(lib.join("math/huge.md"), "x".repeat(notes::MAX_BODY + 1)).unwrap();
    let r = notes::sync(&d, lib).unwrap();
    assert_eq!((r["sent"].as_u64(), r["skipped"].as_array().unwrap().len()), (Some(1), 1));
    let st = state::read(&d).unwrap().unwrap();
    assert_eq!(st["notes"]["list"][0]["id"], "math/quad");
    assert_eq!(st["notes"]["list"][0]["p"], true);

    // the calculator adds a quick note and pins a library note on its own; the next sync pulls and keeps both
    let mut st = st;
    st["notes"]["list"].as_array_mut().unwrap().push(json!({"id": "q5", "f": "earth", "t": "ask about maps", "b": "ask about maps", "u": true}));
    std::fs::write(lib.join("math/other.md"), "second").unwrap();
    let bytes = d.download("/Solvr.tns").unwrap();
    d.upload("/Solvr.tns", &core_link::tns::write_state(&bytes, &json!({"notes": st["notes"]})).unwrap()).unwrap();
    let r = notes::sync(&d, lib).unwrap();
    assert_eq!(r["pulled"], json!(["earth/q5"]));
    assert_eq!(std::fs::read_to_string(lib.join("earth/q5.md")).unwrap().contains("ask about maps"), true);
    let st = state::read(&d).unwrap().unwrap();
    let ids: Vec<&str> = st["notes"]["list"].as_array().unwrap().iter().map(|n| n["id"].as_str().unwrap()).collect();
    assert_eq!(ids, vec!["earth/q5", "math/other", "math/quad"]);
    assert!(st["notes"]["list"].as_array().unwrap().iter().all(|n| n["u"].is_null()));
    let l = notes::list_calc(&d).unwrap();
    assert_eq!(l["notes"].as_array().unwrap().len(), 3);
}

#[test]
fn sync_refuses_when_no_room() {
    let tns = std::fs::read(concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/solvr-fresh.tns")).unwrap();
    let d = MockDevice::new(tns.len() as u64 + 1_000_000); // less than the 2 MB reserve is free
    d.upload("/Solvr.tns", &tns).unwrap();
    let t = tempfile::tempdir().unwrap();
    std::fs::write(t.path().join("a.md"), "hello").unwrap();
    assert!(notes::sync(&d, t.path()).unwrap_err().to_string().contains("not enough room"));
    assert_eq!(d.download("/Solvr.tns").unwrap(), tns);
}

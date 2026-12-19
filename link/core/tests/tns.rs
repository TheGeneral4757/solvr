use core_link::tns::*;
use serde_json::json;
use std::path::PathBuf;

fn fx(p: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures").join(p)
}

/// Fixtures present here: committed fresh one, plus any local OS-saved ones (not in git).
fn all() -> Vec<Vec<u8>> {
    let mut v = vec![std::fs::read(fx("solvr-fresh.tns")).unwrap()];
    for n in ["local/calcref.tns", "local/Solver.tns", "local/saved/Solvr.tns"] {
        let alt = std::env::var("SOLVR_LOCAL_FIXTURES").map(|d| PathBuf::from(d).join(n));
        if let Ok(b) = std::fs::read(fx(n)).or_else(|_| std::fs::read(alt.unwrap_or_default())) {
            v.push(b);
        }
    }
    v
}

#[test]
fn container_roundtrip_is_byte_exact() {
    for b in all() {
        let t = parse(&b).unwrap();
        assert_eq!(t.entries.len(), 2);
        assert_eq!(t.to_bytes(), b);
    }
}

#[test]
fn fresh_decodes_and_has_no_state() {
    let b = std::fs::read(fx("solvr-fresh.tns")).unwrap();
    let t = parse(&b).unwrap();
    let x = decode_part(t.part("Problem1.xml").unwrap()).unwrap();
    assert!(x.starts_with(b"TIXC0100"));
    assert!(x.windows(8).any(|w| w == b"platform"));
    assert_eq!(read_state(&b).unwrap(), None);
}

#[test]
fn lua_json_roundtrip() {
    let v = json!({"v":3,"hist":["x+1=2","a\"b\n"],"text":"","settings":{"explain":true,"size":2},
        "memory":{"a":1.5},"forms":{"lin":{"a":"1,2;2,4"}},"empty":[]});
    assert_eq!(from_lua(&to_lua(&v)).unwrap(), v);
    assert_eq!(from_lua("{1,2,x=3}").unwrap(), json!({"1":1,"2":2,"x":3}));
    assert_eq!(from_lua("{ 'a', \"b\\65\" }").unwrap(), json!(["a", "bA"]));
}

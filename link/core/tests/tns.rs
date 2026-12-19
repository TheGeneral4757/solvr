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

fn saved() -> Option<Vec<u8>> {
    all().into_iter().nth(3)
}

fn check_consistent(b: &[u8]) {
    let t = parse(b).unwrap();
    assert_eq!(t.to_bytes(), b);
    let tl = &t.tail;
    let (mut q, mut off) = (0, 0);
    let mut starts = Vec::new();
    for e in &t.entries {
        starts.push(off);
        off += if e.has_sig { 4 } else { 10 } + 26 + e.name.len() + e.extra.len() + e.data.len();
    }
    for e in &t.entries {
        assert_eq!(decode_part(e).is_ok(), true);
    }
    let u32at = |o: usize| u32::from_le_bytes(tl[o..o + 4].try_into().unwrap());
    for (i, e) in t.entries.iter().enumerate() {
        assert_eq!(&tl[q..q + 4], b"PK\x01\x02");
        let nl = u16::from_le_bytes([tl[q + 28], tl[q + 29]]) as usize;
        assert_eq!(&tl[q + 46..q + 46 + nl], e.name.as_bytes());
        assert_eq!(&tl[q + 16..q + 28], &e.hdr[10..22]);
        assert_eq!(u32at(q + 42) as usize, starts[i]);
        q += 46 + nl;
    }
    assert_eq!(&tl[q..q + 4], b"TIPD");
    assert_eq!(u32at(q + 12) as usize, q);
    assert_eq!(u32at(q + 16) as usize, off);
}

#[test]
fn saved_state_reads() {
    let Some(b) = saved() else { return };
    let s = read_state(&b).unwrap().unwrap();
    assert_eq!(s["v"], json!(2));
    assert_eq!(s["settings"]["size"], json!(2));
    assert_eq!(s["settings"]["explain"], json!(false));
    for k in ["hist", "text", "settings", "recent", "memory", "forms", "places"] {
        assert!(s.get(k).is_some(), "{k}");
    }
}

#[test]
fn write_then_read_on_fresh_and_saved() {
    let st = json!({"v":3,"hist":["x+1=2","a\"b\n\u{b2}\\"],"text":"2x=4","settings":{"explain":true,"size":3},
        "memory":{"a":1.5,"b":-2},"forms":{"lin":{"a":"1,2;2,4"}},"recent":["lin"],"places":{},
        "inbox":[{"id":"1","kind":"note","title":"t","body":"b\nc","date":"2026-12-19 10:00","by":"claude","opened":false}],
        "link":{"free":1234567,"synced":"2026-12-19 10:00"}});
    let want = {
        // empty tables read back as []
        let mut w = st.clone();
        w["places"] = json!([]);
        w
    };
    let mut files = vec![std::fs::read(fx("solvr-fresh.tns")).unwrap()];
    files.extend(saved());
    for b in files {
        let w = write_state(&b, &st).unwrap();
        check_consistent(&w);
        assert_eq!(read_state(&w).unwrap().unwrap(), want);
        // writing again replaces in place
        let w2 = write_state(&w, &want).unwrap();
        assert_eq!(read_state(&w2).unwrap().unwrap(), want);
        assert_eq!(parse(&w2).unwrap().part("Problem1.xml").unwrap().hdr[14..18], parse(&w2).unwrap().part("Problem1.xml").unwrap().hdr[18..22]);
    }
}

#[test]
fn saved_roundtrip_keeps_state_and_script() {
    let Some(b) = saved() else { return };
    let s = read_state(&b).unwrap().unwrap();
    let w = write_state(&b, &s).unwrap();
    check_consistent(&w);
    assert_eq!(read_state(&w).unwrap().unwrap(), s);
    let (a, c) = (parse(&b).unwrap(), parse(&w).unwrap());
    let cut = |e: &Entry| {
        let x = decode_part(e).unwrap();
        let i = x.windows(10).position(|w| w == b"<sc:state>").unwrap();
        x[..i].to_vec()
    };
    assert_eq!(cut(a.part("Problem1.xml").unwrap()), cut(c.part("Problem1.xml").unwrap()));
    assert_eq!(a.part("Document.xml").unwrap().data, c.part("Document.xml").unwrap().data);
}

#[test]
fn lua_json_roundtrip() {
    let v = json!({"v":3,"hist":["x+1=2","a\"b\n"],"text":"","settings":{"explain":true,"size":2},
        "memory":{"a":1.5},"forms":{"lin":{"a":"1,2;2,4"}},"empty":[]});
    assert_eq!(from_lua(&to_lua(&v)).unwrap(), v);
    assert_eq!(from_lua("{1,2,x=3}").unwrap(), json!({"1":1,"2":2,"x":3}));
    assert_eq!(from_lua("{ 'a', \"b\\65\" }").unwrap(), json!(["a", "bA"]));
}

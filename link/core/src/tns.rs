//! Read and write Solvr.tns (TIMLP container, method-13 parts, DES-XOR; keystream as in ~/GitHub/Luna/luna.c).
//! Lane A.
//!
//! Container: 10-byte magic `*TIMLP0xxx`, then zip-style local entries (the first has no `PK\3\4`
//! signature, the magic replaces it), then a plain zip central directory + end record.
//! Method 13 part = 40-byte header + raw deflate, XORed with a 3DES-ECB counter keystream.
//! Luna uses fixed keys. The calculator OS derives keys per file from the header: NOT solved,
//! so OS-saved files cannot be decoded yet (see `decode_part`).

use crate::{Result, State};
use anyhow::{anyhow, bail};
use des::cipher::{generic_array::GenericArray, BlockEncrypt, KeyInit};
use flate2::read::DeflateDecoder;
use serde_json::{Map, Value};
use std::io::Read;

const MAGIC_LEN: usize = 10;
const HDR_LEN: usize = 40;
const LUNA_KEYS: [u8; 24] = [
    0x16, 0xA7, 0xA7, 0x32, 0x68, 0xA7, 0xBA, 0x73, 0xD9, 0xA8, 0x86, 0xA4, 0x34, 0x45, 0x94, 0x10,
    0x3D, 0x80, 0x8C, 0xB5, 0xDF, 0xB3, 0x80, 0x6B,
];
const LUNA_IV: u32 = 0x6fe2_1307;

pub struct Entry {
    pub has_sig: bool,
    /// Local header after the signature (26 bytes), kept verbatim.
    pub hdr: [u8; 26],
    pub name: String,
    pub extra: Vec<u8>,
    pub data: Vec<u8>,
}

pub struct Tns {
    pub magic: [u8; MAGIC_LEN],
    pub entries: Vec<Entry>,
    /// Central directory and end record, verbatim.
    pub tail: Vec<u8>,
}

fn u16_at(b: &[u8], o: usize) -> usize {
    u16::from_le_bytes([b[o], b[o + 1]]) as usize
}

pub fn parse(d: &[u8]) -> Result<Tns> {
    if d.len() < MAGIC_LEN || &d[..7] != b"*TIMLP0" {
        bail!("not a TIMLP document");
    }
    let mut p = MAGIC_LEN;
    let mut entries = Vec::new();
    loop {
        let has_sig = !entries.is_empty();
        if has_sig {
            if d.get(p..p + 4) != Some(b"PK\x03\x04") {
                break;
            }
            p += 4;
        }
        if p + 26 > d.len() {
            bail!("truncated entry header");
        }
        let hdr: [u8; 26] = d[p..p + 26].try_into()?;
        let cs = u32::from_le_bytes(hdr[14..18].try_into()?) as usize;
        let (nl, el) = (u16_at(&hdr, 22), u16_at(&hdr, 24));
        let s = p + 26;
        let end = s + nl + el + cs;
        if end > d.len() {
            bail!("truncated entry data");
        }
        entries.push(Entry {
            has_sig,
            hdr,
            name: String::from_utf8_lossy(&d[s..s + nl]).into(),
            extra: d[s + nl..s + nl + el].to_vec(),
            data: d[s + nl + el..end].to_vec(),
        });
        p = end;
    }
    Ok(Tns { magic: d[..MAGIC_LEN].try_into()?, entries, tail: d[p..].to_vec() })
}

impl Tns {
    pub fn to_bytes(&self) -> Vec<u8> {
        let mut o = self.magic.to_vec();
        for e in &self.entries {
            if e.has_sig {
                o.extend_from_slice(b"PK\x03\x04");
            }
            o.extend_from_slice(&e.hdr);
            o.extend_from_slice(e.name.as_bytes());
            o.extend_from_slice(&e.extra);
            o.extend_from_slice(&e.data);
        }
        o.extend_from_slice(&self.tail);
        o
    }
    pub fn part(&self, name: &str) -> Option<&Entry> {
        self.entries.iter().find(|e| e.name == name)
    }
}

/// XOR with the Luna keystream (self-inverse). `buf` is the data after the 40-byte header.
pub fn luna_crypt(buf: &mut [u8]) {
    let c = des::TdesEde3::new(GenericArray::from_slice(&LUNA_KEYS));
    for (i, ch) in buf.chunks_mut(8).enumerate() {
        let mut b = [0u8; 8];
        b[4..].copy_from_slice(&LUNA_IV.wrapping_add((i % 1024) as u32).to_le_bytes());
        let mut g = GenericArray::clone_from_slice(&b);
        c.encrypt_block(&mut g);
        ch.iter_mut().zip(g.iter()).for_each(|(x, y)| *x ^= y);
    }
}

/// Plaintext (TIXC tokenised XML) of a method-13 part. Only works for Luna-keyed parts.
pub fn decode_part(e: &Entry) -> Result<Vec<u8>> {
    if e.data.len() < HDR_LEN {
        bail!("part {} too short", e.name);
    }
    let mut body = e.data[HDR_LEN..].to_vec();
    luna_crypt(&mut body);
    let mut out = Vec::new();
    DeflateDecoder::new(&body[..])
        .read_to_end(&mut out)
        .map_err(|_| anyhow!("part {}: cannot decode (OS-saved files use per-file keys; not supported yet)", e.name))?;
    Ok(out)
}

/// The saved on.save table, or None if the document was never saved with state.
pub fn read_state(tns: &[u8]) -> Result<Option<State>> {
    let t = parse(tns)?;
    let p = t.part("Problem1.xml").ok_or_else(|| anyhow!("no Problem1.xml"))?;
    let _plain = decode_part(p)?;
    // Luna-built, never saved: no state. Where the OS puts state is still unknown.
    Ok(None)
}

/// The same document with its saved state replaced by `state`.
pub fn write_state(_tns: &[u8], _state: &State) -> Result<Vec<u8>> {
    bail!("write_state: location of saved state in Problem1.xml and OS key derivation are unknown")
}

// ---- Lua table text <-> JSON (docs/state.md types) ----

/// JSON -> Lua table literal. Arrays become lists, objects become string-keyed tables.
pub fn to_lua(v: &Value) -> String {
    match v {
        Value::Null => "nil".into(),
        Value::Bool(b) => b.to_string(),
        Value::Number(n) => n.to_string(),
        Value::String(s) => format!("{s:?}"),
        Value::Array(a) => format!("{{{}}}", a.iter().map(to_lua).collect::<Vec<_>>().join(",")),
        Value::Object(m) => format!(
            "{{{}}}",
            m.iter().map(|(k, v)| format!("[{k:?}]={}", to_lua(v))).collect::<Vec<_>>().join(",")
        ),
    }
}

/// Lua table literal -> JSON. A table with only positional items is an array, else an object
/// (number keys become string keys). Empty table = empty array.
pub fn from_lua(s: &str) -> Result<Value> {
    let b = s.as_bytes();
    let mut p = 0;
    let v = lua_val(b, &mut p)?;
    lua_ws(b, &mut p);
    if p != b.len() {
        bail!("trailing text at {p}");
    }
    Ok(v)
}

fn lua_ws(b: &[u8], p: &mut usize) {
    while *p < b.len() && b[*p].is_ascii_whitespace() {
        *p += 1;
    }
}

fn lua_val(b: &[u8], p: &mut usize) -> Result<Value> {
    lua_ws(b, p);
    match b.get(*p).copied() {
        Some(b'{') => {
            *p += 1;
            let (mut arr, mut map) = (Vec::new(), Map::new());
            loop {
                lua_ws(b, p);
                match b.get(*p) {
                    Some(b'}') => {
                        *p += 1;
                        break;
                    }
                    Some(b',') | Some(b';') => *p += 1,
                    Some(b'[') => {
                        *p += 1;
                        let k = lua_val(b, p)?;
                        lua_ws(b, p);
                        if b.get(*p) != Some(&b']') {
                            bail!("expected ] at {p}");
                        }
                        *p += 1;
                        lua_ws(b, p);
                        if b.get(*p) != Some(&b'=') {
                            bail!("expected = at {p}");
                        }
                        *p += 1;
                        let v = lua_val(b, p)?;
                        map.insert(key_str(&k), v);
                    }
                    Some(c) if c.is_ascii_alphabetic() || *c == b'_' => {
                        let st = *p;
                        while *p < b.len() && (b[*p].is_ascii_alphanumeric() || b[*p] == b'_') {
                            *p += 1;
                        }
                        let w = std::str::from_utf8(&b[st..*p])?.to_string();
                        lua_ws(b, p);
                        if b.get(*p) == Some(&b'=') {
                            *p += 1;
                            let v = lua_val(b, p)?;
                            map.insert(w, v);
                        } else {
                            *p = st;
                            arr.push(lua_val(b, p)?);
                        }
                    }
                    Some(_) => arr.push(lua_val(b, p)?),
                    None => bail!("unterminated table"),
                }
            }
            if map.is_empty() {
                Ok(Value::Array(arr))
            } else {
                for (i, v) in arr.into_iter().enumerate() {
                    map.insert((i + 1).to_string(), v);
                }
                Ok(Value::Object(map))
            }
        }
        Some(q @ (b'"' | b'\'')) => {
            *p += 1;
            let mut o = Vec::new();
            loop {
                match b.get(*p).copied() {
                    None => bail!("unterminated string"),
                    Some(c) if c == q => {
                        *p += 1;
                        break;
                    }
                    Some(b'\\') => {
                        *p += 1;
                        let c = *b.get(*p).ok_or_else(|| anyhow!("bad escape"))?;
                        *p += 1;
                        if c.is_ascii_digit() {
                            let mut n = (c - b'0') as u32;
                            for _ in 0..2 {
                                if let Some(d) = b.get(*p).filter(|d| d.is_ascii_digit()) {
                                    n = n * 10 + (d - b'0') as u32;
                                    *p += 1;
                                }
                            }
                            o.push(n as u8);
                        } else {
                            o.push(match c {
                                b'n' => b'\n',
                                b't' => b'\t',
                                b'r' => b'\r',
                                b'0' => 0,
                                x => x,
                            });
                        }
                    }
                    Some(c) => {
                        o.push(c);
                        *p += 1;
                    }
                }
            }
            Ok(Value::String(String::from_utf8(o)?))
        }
        Some(_) => {
            let st = *p;
            while *p < b.len() && !matches!(b[*p], b',' | b';' | b'}' | b']' | b'=') && !b[*p].is_ascii_whitespace() {
                *p += 1;
            }
            match std::str::from_utf8(&b[st..*p])? {
                "true" => Ok(Value::Bool(true)),
                "false" => Ok(Value::Bool(false)),
                "nil" => Ok(Value::Null),
                w => Ok(serde_json::from_str::<Value>(w).map_err(|_| anyhow!("bad token {w:?}"))?),
            }
        }
        None => bail!("unexpected end"),
    }
}

fn key_str(k: &Value) -> String {
    match k {
        Value::String(s) => s.clone(),
        o => o.to_string(),
    }
}

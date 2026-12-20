//! Read and write Solvr.tns (TIMLP container, method-13 parts, DES-XOR; keystream as in ~/GitHub/Luna/luna.c).
//! Lane A. The end record after the central directory has signature `TIPD` (not zip's PK 05 06).
//!
//! Container: 10-byte magic `*TIMLP0xxx`, then zip-style local entries (the first has no `PK\3\4`
//! signature, the magic replaces it), then a plain zip central directory + end record.
//! Method 13 part = 40-byte header + raw deflate, XORed with a 3DES-ECB counter keystream.
//! Luna uses fixed keys. The calculator OS derives keys per file from the header: NOT solved,
//! so OS-saved files cannot be decoded yet (see `decode_part`).

use crate::{Result, State};
use anyhow::{anyhow, bail};
use des::cipher::{generic_array::GenericArray, BlockDecrypt, BlockEncrypt, KeyInit};
use flate2::read::DeflateDecoder;
use serde_json::{Map, Value};
use std::io::{Read, Write};

const MAGIC_LEN: usize = 10;
const HDR_LEN: usize = 40;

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

const HDR_KEY: [u8; 24] = [
    0x79, 0xc4, 0xe0, 0xf4, 0x5e, 0xef, 0x7a, 0x5b, 0x70, 0x13, 0x7a, 0x57, 0xc2, 0xfd, 0x3d, 0x2c, 0xc2, 0x70, 0x7c, 0xc1,
    0xad, 0x2f, 0x15, 0x75,
];

fn hdr_cipher() -> des::TdesEde3 {
    des::TdesEde3::new(GenericArray::from_slice(&HDR_KEY))
}

/// 40-byte part header: encrypted <-> plain (5 independent ECB blocks).
fn hdr_crypt(h: &[u8], enc: bool) -> [u8; HDR_LEN] {
    let c = hdr_cipher();
    let mut o = [0u8; HDR_LEN];
    for (i, b) in h.chunks(8).enumerate() {
        let mut g = GenericArray::clone_from_slice(b);
        if enc { c.encrypt_block(&mut g) } else { c.decrypt_block(&mut g) }
        o[i * 8..i * 8 + 8].copy_from_slice(&g);
    }
    o
}

/// 21 key-material bytes -> 24-byte 3DES key: 3 x 56 bits spread over 8 bytes of 7 bits, odd parity.
fn body_key(m: &[u8]) -> [u8; 24] {
    let mut k = [0u8; 24];
    for g in 0..3 {
        let mut v = 0u64;
        for &x in &m[g * 7..g * 7 + 7] {
            v = v << 8 | x as u64;
        }
        for j in 0..8 {
            let b = ((v >> (49 - 7 * j)) & 0x7f) as u8;
            let hi = b << 1;
            k[g * 8 + j] = hi | ((hi.count_ones() + 1) & 1) as u8;
        }
    }
    k
}

/// XOR with the counter keystream of a plain header (self-inverse). `buf` is the data after the header.
fn body_crypt(plain_hdr: &[u8; HDR_LEN], buf: &mut [u8]) {
    let seed = u32::from_le_bytes(plain_hdr[12..16].try_into().unwrap());
    let c = des::TdesEde3::new(GenericArray::from_slice(&body_key(&plain_hdr[16..37])));
    for (i, ch) in buf.chunks_mut(8).enumerate() {
        let mut b = [0u8; 8];
        b[4..].copy_from_slice(&seed.wrapping_add((i % 1024) as u32).to_le_bytes());
        let mut g = GenericArray::clone_from_slice(&b);
        c.encrypt_block(&mut g);
        ch.iter_mut().zip(g.iter()).for_each(|(x, y)| *x ^= y);
    }
}

fn plain_header(e: &Entry) -> Result<[u8; HDR_LEN]> {
    if e.data.len() < HDR_LEN {
        bail!("part {} too short", e.name);
    }
    let h = hdr_crypt(&e.data[..HDR_LEN], false);
    if &h[..8] != b"TIEN0100" {
        bail!("part {}: bad header", e.name);
    }
    Ok(h)
}

/// Plaintext (TIXC tokenised XML) of a method-13 part.
pub fn decode_part(e: &Entry) -> Result<Vec<u8>> {
    let h = plain_header(e)?;
    let mut body = e.data[HDR_LEN..].to_vec();
    body_crypt(&h, &mut body);
    let mut out = Vec::new();
    DeflateDecoder::new(&body[..]).read_to_end(&mut out).map_err(|_| anyhow!("part {}: cannot inflate", e.name))?;
    Ok(out)
}

// ---- Saved state inside Problem1.xml ----
//
// Where it lives (verified on an OS-saved Solvr.tns): Problem1.xml is TIXC tokenised XML. When the
// OS saves a document it appends, right after the `<sc:script>` element, a sibling
//     <sc:state><![CDATA[local s\ns={}\ns["\116\101..."]=...\nreturn s]]>
// i.e. the on.save table as Lua source: one assignment per leaf, every string and key written as
// decimal byte escapes (`\ddd`), nested tables as `s["a"]["b"]=1` after `s["a"]={}`.
// In TIXC a close tag is 0x0E + the element's index in the tag dictionary (indices count first
// appearances of element names, in document order). A never-saved Luna file ends
// `]]>\x0e<script id>` + closes of its ancestors; a new `<sc:state>` is the next new tag, so its
// close is `\x0e<script id + 1>`. The OS also adds sc:cry/legal/schk/guid/md elements on save; we
// leave whatever is there alone.

const STATE_OPEN: &[u8] = b"<sc:state><![CDATA[";
const CDATA_END: &[u8] = b"]]>";

fn find(h: &[u8], n: &[u8]) -> Option<usize> {
    h.windows(n.len()).position(|w| w == n)
}

/// The saved on.save table, or None if the document was never saved with state.
pub fn read_state(tns: &[u8]) -> Result<Option<State>> {
    let t = parse(tns)?;
    let x = decode_part(t.part("Problem1.xml").ok_or_else(|| anyhow!("no Problem1.xml"))?)?;
    let Some(s) = find(&x, STATE_OPEN).map(|i| i + STATE_OPEN.len()) else { return Ok(None) };
    let e = s + find(&x[s..], CDATA_END).ok_or_else(|| anyhow!("unterminated sc:state"))?;
    Ok(Some(state_from_lua(std::str::from_utf8(&x[s..e])?)?))
}

/// The same document with its saved state replaced by `state`.
pub fn write_state(tns: &[u8], state: &State) -> Result<Vec<u8>> {
    let mut t = parse(tns)?;
    let idx = t.entries.iter().position(|e| e.name == "Problem1.xml").ok_or_else(|| anyhow!("no Problem1.xml"))?;
    let mut x = decode_part(&t.entries[idx])?;
    let lua = state_to_lua(state)?;
    if let Some(s) = find(&x, STATE_OPEN).map(|i| i + STATE_OPEN.len()) {
        let e = s + find(&x[s..], CDATA_END).ok_or_else(|| anyhow!("unterminated sc:state"))?;
        x.splice(s..e, lua.into_bytes());
    } else {
        // after the script's `]]>\x0e<id>`; only ancestor closes may follow
        let p = x.windows(4).rposition(|w| &w[..3] == CDATA_END && w[3] == 0x0e).ok_or_else(|| anyhow!("no script end"))?;
        let id = *x.get(p + 4).ok_or_else(|| anyhow!("truncated"))?;
        let rest = &x[p + 5..];
        if id >= 0x7f || rest.len() % 2 != 0 || rest.chunks(2).any(|c| c[0] != 0x0e || c[1] >= id) {
            bail!("unexpected Problem1.xml tail; cannot place sc:state");
        }
        let mut ins = STATE_OPEN.to_vec();
        ins.extend_from_slice(lua.as_bytes());
        ins.extend_from_slice(&[b']', b']', b'>', 0x0e, id + 1]);
        x.splice(p + 5..p + 5, ins);
    }
    encode_part(&mut t.entries[idx], &x)?;
    fix_tail(&mut t)?;
    Ok(t.to_bytes())
}

/// The same document with its Lua script replaced (the viewer template is made this way).
/// The script sits in the first CDATA of Problem1.xml; `]]>` cannot appear inside it.
pub fn set_script(tns: &[u8], lua: &str) -> Result<Vec<u8>> {
    if lua.contains("]]>") {
        bail!("script contains ]]>");
    }
    let mut t = parse(tns)?;
    let idx = t.entries.iter().position(|e| e.name == "Problem1.xml").ok_or_else(|| anyhow!("no Problem1.xml"))?;
    let mut x = decode_part(&t.entries[idx])?;
    let s = find(&x, b"<![CDATA[").ok_or_else(|| anyhow!("no script"))? + 9;
    let e = s + find(&x[s..], CDATA_END).ok_or_else(|| anyhow!("unterminated script"))?;
    x.splice(s..e, lua.bytes());
    encode_part(&mut t.entries[idx], &x)?;
    fix_tail(&mut t)?;
    Ok(t.to_bytes())
}

/// Replace a part's content: deflate, encrypt with its existing header (same key and seed),
/// and set the local-header CRC and sizes the way Luna does (CRC over the stored bytes, both sizes
/// = stored size). The OS writes the untokenised-XML size and another CRC; Luna's variant is what
/// the calculator is known to accept (solvr-fresh.tns).
fn encode_part(e: &mut Entry, plain: &[u8]) -> Result<()> {
    let h = plain_header(e)?;
    let mut z = flate2::write::DeflateEncoder::new(Vec::new(), flate2::Compression::default());
    z.write_all(plain)?;
    let mut body = z.finish()?;
    body_crypt(&h, &mut body);
    let mut d = e.data[..HDR_LEN].to_vec();
    d.extend_from_slice(&body);
    e.hdr[10..14].copy_from_slice(&crc32fast::hash(&d).to_le_bytes());
    e.hdr[14..18].copy_from_slice(&(d.len() as u32).to_le_bytes());
    e.hdr[18..22].copy_from_slice(&(d.len() as u32).to_le_bytes());
    e.data = d;
    Ok(())
}

/// Make the central directory agree with the entries: crc/sizes copied from the local headers,
/// local offsets recomputed, end record's directory size and offset.
fn fix_tail(t: &mut Tns) -> Result<()> {
    let mut offs = Vec::new();
    let mut p = 0;
    for e in &t.entries {
        offs.push(p);
        // the first entry's signature slot holds the 10-byte magic
        p += if e.has_sig { 4 } else { MAGIC_LEN } + 26 + e.name.len() + e.extra.len() + e.data.len();
    }
    let tl = &mut t.tail;
    let mut q = 0;
    while tl.get(q..q + 4) == Some(b"PK\x01\x02") {
        let nl = u16_at(tl, q + 28);
        let (el, cl) = (u16_at(tl, q + 30), u16_at(tl, q + 32));
        let name = String::from_utf8_lossy(&tl[q + 46..q + 46 + nl]).to_string();
        let i = t.entries.iter().position(|e| e.name == name).ok_or_else(|| anyhow!("central entry {name} has no local entry"))?;
        let h = &t.entries[i].hdr;
        tl[q + 16..q + 28].copy_from_slice(&h[10..22]);
        tl[q + 42..q + 46].copy_from_slice(&(offs[i] as u32).to_le_bytes());
        q += 46 + nl + el + cl;
    }
    if tl.get(q..q + 4) != Some(b"TIPD") {
        bail!("no end record (TIPD)");
    }
    tl[q + 12..q + 16].copy_from_slice(&(q as u32).to_le_bytes());
    tl[q + 16..q + 20].copy_from_slice(&(p as u32).to_le_bytes());
    Ok(())
}

// ---- on.save Lua source <-> JSON ----

fn lua_str(s: &str) -> String {
    format!("\"{}\"", s.bytes().map(|b| format!("\\{b:03}")).collect::<String>())
}

/// State JSON -> the OS-style `local s ... return s` chunk. null values are dropped.
pub fn state_to_lua(v: &Value) -> Result<String> {
    fn put(o: &mut String, path: &str, v: &Value) {
        match v {
            Value::Null => {}
            Value::Bool(b) => o.push_str(&format!("{path}={b}\n")),
            Value::Number(n) => o.push_str(&format!("{path}={n}\n")),
            Value::String(s) => o.push_str(&format!("{path}={}\n", lua_str(s))),
            Value::Array(a) => {
                o.push_str(&format!("{path}={{}}\n"));
                for (i, x) in a.iter().enumerate() {
                    put(o, &format!("{path}[{}]", i + 1), x);
                }
            }
            Value::Object(m) => {
                o.push_str(&format!("{path}={{}}\n"));
                for (k, x) in m {
                    put(o, &format!("{path}[{}]", lua_str(k)), x);
                }
            }
        }
    }
    if !v.is_object() {
        bail!("state must be a JSON object");
    }
    let mut o = String::from("local s\n");
    put(&mut o, "s", v);
    o.push_str("return s");
    Ok(o)
}

/// OS-style chunk -> JSON. Lua lists (keys 1..n) become arrays, other tables objects, `{}` an empty array.
pub fn state_from_lua(src: &str) -> Result<Value> {
    let b = src.as_bytes();
    let mut p = 0;
    let mut root = Value::Object(Map::new());
    loop {
        lua_ws(b, &mut p);
        if b[p..].starts_with(b"local s") {
            p += 7;
        } else if b[p..].starts_with(b"return s") {
            break;
        } else if b[p..].starts_with(b"s") {
            p += 1;
            let mut path = Vec::new();
            while b.get(p) == Some(&b'[') {
                p += 1;
                path.push(key_str(&lua_val(b, &mut p)?));
                if b.get(p) != Some(&b']') {
                    bail!("expected ] at {p}");
                }
                p += 1;
            }
            if b.get(p) != Some(&b'=') {
                bail!("expected = at {p}");
            }
            p += 1;
            let val = match lua_val(b, &mut p)? {
                Value::Array(a) if a.is_empty() => Value::Object(Map::new()),
                v => v,
            };
            let mut cur = &mut root;
            for (i, k) in path.iter().enumerate() {
                let m = cur.as_object_mut().ok_or_else(|| anyhow!("assignment into a non-table"))?;
                if i + 1 == path.len() {
                    m.insert(k.clone(), val);
                    break;
                }
                cur = m.get_mut(k).ok_or_else(|| anyhow!("assignment to {k} before its table"))?;
            }
        } else {
            bail!("unexpected state text at {p}");
        }
    }
    Ok(listify(root))
}

fn listify(v: Value) -> Value {
    match v {
        Value::Object(m) => {
            let mut m: Map<String, Value> = m.into_iter().map(|(k, v)| (k, listify(v))).collect();
            let n = m.len();
            if (1..=n).all(|i| m.contains_key(&i.to_string())) {
                Value::Array((1..=n).map(|i| m.remove(&i.to_string()).unwrap()).collect())
            } else {
                Value::Object(m)
            }
        }
        v => v,
    }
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

#[cfg(test)]
mod t {
    #[test]
    fn luna_key_derivation() {
        let luna: [u8; 24] = [
            0x16, 0xA7, 0xA7, 0x32, 0x68, 0xA7, 0xBA, 0x73, 0xD9, 0xA8, 0x86, 0xA4, 0x34, 0x45, 0x94, 0x10, 0x3D, 0x80, 0x8C, 0xB5,
            0xDF, 0xB3, 0x80, 0x6B,
        ];
        // material of Problem1.xml in solvr-fresh.tns (Luna build, keys as in luna.c)
        let m: Vec<u8> = (0..21).map(|i| u8::from_str_radix(&"174e999694eeb9d9521d2348a5083d0235adf66035"[i * 2..i * 2 + 2], 16).unwrap()).collect();
        assert_eq!(super::body_key(&m), luna);
    }
}

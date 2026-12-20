//! PDF -> viewer .tns parts. Viewer code: viewer/viewer.lua, format: docs/solvr-link.md ("Document viewer").
//!
//! Each page is stored twice as packed gray levels (0 = black): a "fit" raster 320 wide (whole page
//! width on the 318x212 screen) and a "zoom" raster 640 wide (2x, panned). The viewer expands the
//! visible crop to a TI.Image string (16-bit RGB555, top bit = drawn) when it draws.

use crate::{tns, Result};
use anyhow::{anyhow, bail};
use std::io::Write;
use std::ops::Range;

pub const FIT_W: usize = 320;
pub const ZOOM_W: usize = 640;
/// Tall pages are scaled down so the zoom raster is at most this high.
const MAX_ZOOM_H: usize = 1100;
/// (fit bits, zoom bits), best first. Used when a document would need too many parts.
pub const LADDER: [(u8, u8); 4] = [(4, 2), (2, 2), (2, 1), (1, 1)];

const VIEWER: &str = include_str!("../../../viewer/viewer.lua");
const TEMPLATE: &[u8] = include_bytes!("../assets/viewer-template.tns");

/// Estimates, not measured on a calculator: a .tns loads whole into RAM, so a part keeps its page
/// data (before compression) under `max_raw` and its file under `max_file`.
#[derive(Debug, Clone, Copy)]
pub struct Limits {
    pub max_raw: usize,
    pub max_file: usize,
    /// Quality steps down the ladder while the document needs more parts than this.
    pub max_parts: usize,
}

impl Default for Limits {
    fn default() -> Self {
        Limits { max_raw: 3 << 20, max_file: 1536 << 10, max_parts: 8 }
    }
}

/// 8-bit gray, 0 = black.
#[derive(Debug, Clone, PartialEq)]
pub struct Gray {
    pub w: usize,
    pub h: usize,
    pub px: Vec<u8>,
}

/// One rendered page: the zoom raster (width `ZOOM_W`, even height) and its text.
pub struct PageIn {
    pub zoom: Gray,
    pub text: String,
}

/// 2x2 box average (width and height must be even).
pub fn halve(g: &Gray) -> Gray {
    let (w, h) = (g.w / 2, g.h / 2);
    let mut px = Vec::with_capacity(w * h);
    for y in 0..h {
        for x in 0..w {
            let i = 2 * y * g.w + 2 * x;
            let s = g.px[i] as u32 + g.px[i + 1] as u32 + g.px[i + g.w] as u32 + g.px[i + g.w + 1] as u32;
            px.push(((s + 2) / 4) as u8);
        }
    }
    Gray { w, h, px }
}

/// Pack to `bits` per pixel, MSB first, level 0 = black. Width must be a multiple of 8.
pub fn pack(g: &Gray, bits: u8) -> Vec<u8> {
    assert!(matches!(bits, 1 | 2 | 4) && g.w % 8 == 0);
    let max = (1u32 << bits) - 1;
    let per = (8 / bits) as usize;
    g.px.chunks(per)
        .map(|c| c.iter().fold(0u8, |a, &p| (a << bits) | ((p as u32 * max + 127) / 255) as u8))
        .collect()
}

/// Lua string literal body; ASCII only, no raw newline, never `]]>` (the script sits in a CDATA).
pub fn lua_str(b: &[u8]) -> String {
    let mut o = String::with_capacity(b.len() + 2);
    o.push('"');
    for (i, &c) in b.iter().enumerate() {
        let next_digit = b.get(i + 1).map_or(false, |n| n.is_ascii_digit());
        match c {
            b'"' | b'\\' | b'>' | 0..=31 | 127..=255 => {
                if next_digit {
                    o.push_str(&format!("\\{c:03}"));
                } else {
                    o.push_str(&format!("\\{c}"));
                }
            }
            _ => o.push(c as char),
        }
    }
    o.push('"');
    o
}

/// A page ready for the script.
pub struct Page {
    pub lua: String,
    /// Bytes of page data once loaded (what a part's RAM budget counts).
    pub raw: usize,
    /// Deflated size of `lua`, a slightly high estimate of its share of the file.
    pub file: usize,
}

pub fn encode_page(p: &PageIn, fit_bits: u8, zoom_bits: u8) -> Page {
    let fit = halve(&p.zoom);
    let (f, z) = (pack(&fit, fit_bits), pack(&p.zoom, zoom_bits));
    let text = p.text.as_bytes();
    let lua = format!(
        "{{fw={},fh={},fb={},f={},zw={},zh={},zb={},z={},t={}}},\n",
        fit.w, fit.h, fit_bits, lua_str(&f), p.zoom.w, p.zoom.h, zoom_bits, lua_str(&z), lua_str(text)
    );
    let mut d = flate2::write::DeflateEncoder::new(Vec::new(), flate2::Compression::default());
    d.write_all(lua.as_bytes()).unwrap();
    let file = d.finish().unwrap().len();
    Page { raw: f.len() + z.len() + text.len(), file, lua }
}

/// Greedy split into runs of pages; a part holds at least one page.
pub fn split(sizes: &[(usize, usize)], max_raw: usize, max_file: usize) -> Vec<Range<usize>> {
    let mut out = vec![];
    let (mut start, mut raw, mut file) = (0, 0, 0);
    for (i, &(r, f)) in sizes.iter().enumerate() {
        if i > start && (raw + r > max_raw || file + f > max_file) {
            out.push(start..i);
            (start, raw, file) = (i, 0, 0);
        }
        raw += r;
        file += f;
    }
    if start < sizes.len() {
        out.push(start..sizes.len());
    }
    out
}

pub struct PartFile {
    pub name: String,
    pub first: usize,
    pub last: usize,
    pub bytes: Vec<u8>,
}

pub struct Converted {
    pub parts: Vec<PartFile>,
    pub pages: usize,
    pub fit_bits: u8,
    pub zoom_bits: u8,
}

/// File-name safe stem: ASCII letters, digits, `-` and `_`, at most 24 characters.
pub fn safe_stem(s: &str) -> String {
    let t: String = s.chars().map(|c| if c.is_ascii_alphanumeric() || c == '-' || c == '_' { c } else { '-' }).take(24).collect();
    let t = t.trim_matches('-');
    if t.is_empty() { "doc".into() } else { t.into() }
}

fn script(title: &str, files: &[String], part: usize, first: usize, total: usize, pages: &[&Page]) -> String {
    let names: Vec<String> = files.iter().map(|f| lua_str(f.as_bytes())).collect();
    format!(
        "platform.apilevel = \"1.0\"\nDOC={{title={},part={},parts={},first={},total={},files={{{}}},pages={{\n{}}}}}\n{}",
        lua_str(title.as_bytes()),
        part,
        files.len(),
        first,
        total,
        names.join(","),
        pages.iter().map(|p| p.lua.as_str()).collect::<String>(),
        VIEWER
    )
}

/// Build the part files from rendered pages. Steps quality down the ladder while there are more than `max_parts`.
pub fn convert_pages(pages: &[PageIn], stem: &str, lim: &Limits) -> Result<Converted> {
    if pages.is_empty() {
        bail!("the document has no pages");
    }
    let stem = safe_stem(stem);
    for (n, &(fb, zb)) in LADDER.iter().enumerate() {
        let enc: Vec<Page> = pages.iter().map(|p| encode_page(p, fb, zb)).collect();
        let sizes: Vec<_> = enc.iter().map(|p| (p.raw, p.file)).collect();
        let runs = split(&sizes, lim.max_raw, lim.max_file);
        if runs.len() > lim.max_parts && n + 1 < LADDER.len() {
            continue;
        }
        let files: Vec<String> =
            if runs.len() == 1 { vec![format!("{stem}.tns")] } else { (1..=runs.len()).map(|i| format!("{stem}-{i}of{}.tns", runs.len())).collect() };
        let mut parts = vec![];
        for (i, r) in runs.iter().enumerate() {
            let refs: Vec<&Page> = enc[r.clone()].iter().collect();
            let lua = script(&stem, &files, i + 1, r.start + 1, pages.len(), &refs);
            parts.push(PartFile { name: files[i].clone(), first: r.start + 1, last: r.end, bytes: tns::set_script(TEMPLATE, &lua)? });
        }
        return Ok(Converted { parts, pages: pages.len(), fit_bits: fb, zoom_bits: zb });
    }
    unreachable!()
}

/// Render every page and pull its text. Pure Rust (hayro + pdf-extract); no system libraries.
pub fn render_pdf(data: &[u8]) -> Result<Vec<PageIn>> {
    use hayro::{hayro_interpret::InterpreterSettings, hayro_syntax::Pdf, render, PixmapSettings, RenderCache, RenderSettings};
    let pdf = Pdf::new(data.to_vec()).map_err(|e| anyhow!("cannot read the PDF: {e:?}"))?;
    let texts = std::panic::catch_unwind(|| pdf_extract::extract_text_from_mem_by_pages(data)).ok().and_then(|r| r.ok()).unwrap_or_default();
    let cache = RenderCache::new();
    let mut out = vec![];
    for (i, page) in pdf.pages().iter().enumerate() {
        let (pw, ph) = page.render_dimensions();
        let scale = (ZOOM_W as f32 / pw).min(MAX_ZOOM_H as f32 / ph);
        let pm = render(
            page,
            &cache,
            &InterpreterSettings::default(),
            &RenderSettings::default(),
            &PixmapSettings { x_scale: scale, y_scale: scale, bg_color: hayro::vello_cpu::color::palette::css::WHITE },
        );
        let (w, h) = (pm.width() as usize, pm.height() as usize);
        // centre on a white ZOOM_W x even-height canvas
        let h2 = h + h % 2;
        let mut px = vec![255u8; ZOOM_W * h2];
        let (x0, rgba) = ((ZOOM_W - w.min(ZOOM_W)) / 2, pm.data_as_u8_slice());
        for y in 0..h {
            for x in 0..w.min(ZOOM_W) {
                let p = &rgba[(y * w + x) * 4..][..3];
                px[y * ZOOM_W + x0 + x] = ((p[0] as u32 * 77 + p[1] as u32 * 150 + p[2] as u32 * 29) >> 8) as u8;
            }
        }
        let text = texts.get(i).map(|t| clean_text(t)).unwrap_or_default();
        out.push(PageIn { zoom: Gray { w: ZOOM_W, h: h2, px }, text });
    }
    Ok(out)
}

/// Collapse runs of blanks, keep line breaks, cap the length.
pub fn clean_text(t: &str) -> String {
    let lines: Vec<String> = t.lines().map(|l| l.split_whitespace().collect::<Vec<_>>().join(" ")).filter(|l| !l.is_empty()).collect();
    lines.join("\n").chars().take(6000).collect()
}

pub fn convert_pdf(data: &[u8], stem: &str, lim: &Limits) -> Result<Converted> {
    convert_pages(&render_pdf(data)?, stem, lim)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn unlua(s: &str) -> Vec<u8> {
        let b = s.as_bytes();
        let (mut o, mut i) = (vec![], 1);
        while i < b.len() - 1 {
            if b[i] == b'\\' {
                let mut j = i + 1;
                while j < b.len() - 1 && j < i + 4 && b[j].is_ascii_digit() {
                    j += 1;
                }
                o.push(s[i + 1..j].parse::<u32>().unwrap() as u8);
                i = j;
            } else {
                o.push(b[i]);
                i += 1;
            }
        }
        o
    }

    fn page(v: u8) -> PageIn {
        PageIn { zoom: Gray { w: ZOOM_W, h: 8, px: vec![v; ZOOM_W * 8] }, text: "hello  world\n\n second".into() }
    }

    #[test]
    fn pack_levels() {
        let g = Gray { w: 8, h: 1, px: vec![0, 255, 0, 255, 0, 255, 0, 255] };
        assert_eq!(pack(&g, 1), vec![0b01010101]);
        assert_eq!(pack(&g, 2), vec![0b00110011, 0b00110011]);
        assert_eq!(pack(&g, 4), vec![0x0f, 0x0f, 0x0f, 0x0f]);
        let mid = Gray { w: 8, h: 1, px: vec![128; 8] };
        assert_eq!(pack(&mid, 2), vec![0b10101010; 2]);
    }

    #[test]
    fn halve_averages() {
        let g = Gray { w: 2, h: 2, px: vec![0, 255, 255, 0] };
        assert_eq!(halve(&g).px, vec![128]);
    }

    #[test]
    fn lua_escapes_round_trip() {
        let all: Vec<u8> = (0..=255).chain(*b"1\0012\"]]>").collect();
        let s = lua_str(&all);
        assert!(s.is_ascii() && !s.contains("]]>") && !s.contains('\n'));
        assert_eq!(unlua(&s), all);
    }

    #[test]
    fn split_respects_limits() {
        let sizes = [(10, 1), (10, 1), (10, 1), (10, 1)];
        assert_eq!(split(&sizes, 25, 100), vec![0..2, 2..4]);
        assert_eq!(split(&sizes, 100, 2), vec![0..2, 2..4]);
        assert_eq!(split(&[(50, 1), (50, 1)], 10, 10), vec![0..1, 1..2]); // oversize page still gets a part
        assert!(split(&[], 1, 1).is_empty());
    }

    #[test]
    fn parts_are_valid_tns_with_the_script() {
        let pages: Vec<_> = (0..5).map(|i| page(i * 50)).collect();
        let lim = Limits { max_raw: 2 * (320 * 4 / 2 * 4 + 640 * 8 / 4 + 20), ..Limits::default() };
        let c = convert_pages(&pages, "My Doc.pdf", &lim).unwrap();
        assert!(c.parts.len() > 1);
        assert_eq!(c.parts[0].name, format!("My-Doc-pdf-1of{}.tns", c.parts.len()));
        assert_eq!(c.parts.iter().map(|p| p.last - p.first + 1).sum::<usize>(), 5);
        for p in &c.parts {
            assert!(p.bytes.len() < lim.max_file);
            let t = tns::parse(&p.bytes).unwrap();
            let x = tns::decode_part(t.part("Problem1.xml").unwrap()).unwrap();
            let x = String::from_utf8_lossy(&x);
            assert!(x.contains("DOC={title=\"My-Doc-pdf\"") && x.contains("function on.paint"));
        }
    }

    #[test]
    fn too_many_parts_lowers_quality() {
        let pages: Vec<_> = (0..4).map(|_| page(100)).collect();
        let lim = Limits { max_raw: 1000, max_parts: 2, ..Limits::default() };
        let c = convert_pages(&pages, "d", &lim).unwrap();
        assert_eq!((c.fit_bits, c.zoom_bits), (1, 1)); // never fits, so the last rung
        assert_eq!(convert_pages(&pages, "d", &Limits::default()).unwrap().fit_bits, 4);
    }

    #[test]
    fn renders_a_pdf_with_text() {
        let stream = "BT /F1 48 Tf 50 700 Td (Hello Nspire) Tj ET";
        let objs = [
            "<</Type/Catalog/Pages 2 0 R>>".to_string(),
            "<</Type/Pages/Kids[3 0 R]/Count 1>>".to_string(),
            "<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>".to_string(),
            format!("<</Length {}>>\nstream\n{stream}\nendstream", stream.len()),
            "<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>".to_string(),
        ];
        let mut pdf = b"%PDF-1.4\n".to_vec();
        let mut offs = vec![];
        for (i, o) in objs.iter().enumerate() {
            offs.push(pdf.len());
            pdf.extend(format!("{} 0 obj\n{o}\nendobj\n", i + 1).bytes());
        }
        let xref = pdf.len();
        pdf.extend(format!("xref\n0 {}\n0000000000 65535 f \n", objs.len() + 1).bytes());
        for o in offs {
            pdf.extend(format!("{o:010} 00000 n \n").bytes());
        }
        pdf.extend(format!("trailer\n<</Size {}/Root 1 0 R>>\nstartxref\n{xref}\n%%EOF\n", objs.len() + 1).bytes());
        let pages = render_pdf(&pdf).unwrap();
        assert_eq!(pages.len(), 1);
        assert_eq!(pages[0].zoom.w, ZOOM_W);
        assert!(pages[0].zoom.px.iter().any(|&p| p < 100), "text drawn");
        assert!(pages[0].text.contains("Hello"), "text {:?}", pages[0].text);
        assert!(render_pdf(b"not a pdf").is_err());
    }
}

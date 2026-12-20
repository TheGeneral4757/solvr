---
tags: [solvr, state]
created: 2026-12-19
---

# Saved state (on.save v3)

`on.save` in `src/app.lua` returns one Lua table. The calculator stores it inside `Solvr.tns` when the document is saved. solvr-link reads it out, and writes it back during a carry-over update. This page is the contract between the two.

Rules:
- Only strings, numbers, booleans and tables of those. No functions, no cycles.
- Unknown keys are ignored on both sides. A missing key means "default".
- `on.restore` must still read v2 saves (no `v` = 1, `v = 2`).
- The calculator owns the top-level keys. The PC only writes into `link`, plus `inbox[i].opened` stays calc-owned.

## Top level

| Key | Type | Owner | Meaning |
|---|---|---|---|
| `v` | number | calc | `3` |
| `hist` | list of strings | calc | Smart box history, newest last, max 30 |
| `text` | string | calc | Smart box text at save time |
| `settings` | table | calc | See Settings below |
| `recent` | list of solver ids | calc | Recently used solvers |
| `memory` | table name -> number | calc | Stored variables |
| `forms` | table solver id -> table | calc | Last form values (strings/numbers). The regression grid is one string `"1,2;2,4"` |
| `lastAnswer` | string | calc | `ans` |
| `places` | table solver id -> number | calc | Per-solver decimal places override (1..8) |
| `stats` | table | calc | Study stats. See Study stats below. Absent until something is solved |
| `subject` | string | calc | Last home subject: `Math`, `Science`, `Earth`, `Computer` or `Notes`. Unknown or missing = `Math` |
| `notes` | table | calc, PC rewrites `list` on sync | See Notes below |
| `inbox` | list of Inbox items | PC adds, calc sets `opened` | What solvr-link sent |
| `link` | table | PC | See Link below |

## Settings

Every value is an option index (1-based) into the Settings screen list, except `explain` (boolean).

| Key | Options |
|---|---|
| `lineForm` | Slope-intercept, Standard, Point-slope |
| `numbers` | Fractions, Decimals |
| `explain` | false = Answer-key, true = Explain |
| `stepMode` | All at once, One at a time, Focus |
| `size` | Small, Normal, Large |
| `sysMethod` | Auto, Substitution, Elimination |
| `quadMethod` | Auto, Factor, Formula, Complete square |
| `places` | Auto, 0, 1, 2, 3, 4, 5, 6 |
| `work` | Paper, Compact |
| `arith` | Hide, Show |
| `theme` | Dark, Light (missing = Dark) |

## Study stats (`stats`)

Counts each solve once (a rounding re-solve or revisiting a problem in a `;` list does not count). Kept small: all-time counts plus the last 8 ISO weeks. Missing or malformed parts read as zero; a save without `stats` restores to zero.

| Key | Type | Meaning |
|---|---|---|
| `n` | number | Total solved |
| `s` | table solver id -> number | Solved per solver, all time |
| `g` | table group name -> number | Solved per topic (the solver's group, like `Quadratics`), all time |
| `w` | table `YYYY-Www` -> (table solver id -> number) | Solved per ISO week, newest 8 weeks. Only counted when the calculator clock is set (a time after 2017); otherwise only `n`, `s` and `g` grow |

Example: `stats = { n = 5, s = { quadratic = 3, linreg = 2 }, g = { Quadratics = 3, Stats = 2 }, w = { ["2026-W51"] = { quadratic = 3, linreg = 2 } } }`. solvr-link reads it with `solvr-link stats` (`--json`) and the MCP tool `study_stats`; it never writes it.

## Inbox item

| Key | Type | Meaning |
|---|---|---|
| `id` | string | Unique, set by the PC |
| `kind` | string | `note`, `doc`, `problem` |
| `title` | string | Shown in the list |
| `body` | string | Plain text (notes, worked problems). Empty for `doc` |
| `date` | string | `YYYY-MM-DD HH:MM`, when sent |
| `by` | string | `james` or `claude` |
| `opened` | boolean | Set by the calc when opened |

## Notes

`notes = { list = { note, ... } }`. Short keys keep it small. Caps (the PC skips what does not fit, the calc drops it on restore): 80 notes, 3000 bytes of text per note, 60000 in all, titles 60 bytes. Older saves have no `notes` key: that means no notes.

| Key | Type | Meaning |
|---|---|---|
| `id` | string | Library path without `.md` (`math/quadratics`), or `q<time>` for a quick note made on the calc. Unique, max 64 |
| `f` | string | Folder: `math`, `science`, `earth`, `computer`, `other` |
| `t` | string | Title |
| `b` | string | Body, Markdown-lite (below) |
| `k` | string | `f` = formula sheet. Absent = note |
| `p` | boolean | Pinned (absent = not). The calc can pin; a pin set on the calc survives a sync (pins are the union of library and calc) |
| `u` | boolean | Unsynced quick note (typed on the calc, not in the library yet). solvr-link pulls it into the library and the next list has it as a normal note |
| `d` | string | `YYYY-MM-DD` it was made (quick notes) |

Body the calc draws: `# ` and `## ` headings, `- ` bullets (indent 2 spaces per level, 2 levels), `1. ` numbered lists, `**bold**`, blank lines, and `[label](solvr:solver_id)` which becomes a numbered link (press that digit to open the solver; unknown ids show as plain text). Everything else is plain text. solvr-link removes images, turns web links and `[[wiki]]` links into their text and strips front matter.

Owners: the calc owns `p`, `u` and quick notes it creates; the PC owns everything else in `list` and replaces it on `solvr-link notes sync` (the PC copy is the master). The calc may delete only its own unsynced quick notes.

## Link (written by the PC)

| Key | Type | Meaning |
|---|---|---|
| `lastBackup` | string | `YYYY-MM-DD HH:MM` of the last backup. Shown on About |
| `free` | number | Free storage in bytes at the last sync |
| `total` | number | Total storage in bytes |
| `update` | string | Version of a newer release ready to install, or absent. Shows "update ready, plug in to install" |
| `synced` | string | `YYYY-MM-DD HH:MM` of the last sync |

## On disk (PC side)

solvr-link stores the table as JSON. Lua lists become JSON arrays, other tables become objects. Number keys are not used anywhere in this layout.

## In the .tns

Verified on a calculator-saved `Solvr.tns` (2026-12-19). Code: `link/core/src/tns.rs`.

| Layer | Detail |
|---|---|
| Container | `*TIMLP0xxx` magic, zip-style local entries (first has no `PK\3\4`), central directory, then a `TIPD` end record (zip's `PK\5\6` is replaced). Parts: `Document.xml`, `Problem1.xml`, both method 13. |
| Part | 40-byte header (3DES-EDE3-ECB with a fixed key, plain form starts `TIEN0100`: seed at 12..16, 21 bytes of key material at 16..37) + raw deflate, XORed with a 3DES counter keystream whose key comes from that material. The OS gives each part its own material. |
| Content | TIXC tokenised XML. Close tag = `0x0E` + the tag's dictionary index. |
| State | Sibling element right after `<sc:script>`: `<sc:state><![CDATA[ ... ]]>`. A never-saved file has none. |
| State text | The on.save table as Lua source: `local s`, `s={}`, one assignment per leaf, `return s`. Strings and keys are all decimal byte escapes (`\116\101\120\116` = `text`). Nested: `s["settings"]={}` then `s["settings"]["size"]=2`. |

Writing: replace the CDATA text, or for a never-saved file insert `<sc:state>...` after the script with close token `0x0E` + (script index + 1). Then re-deflate, re-encrypt with the part's own header, and fix the local header (CRC over the stored bytes, both sizes = stored size, as Luna does) and the central directory (crc, sizes, offsets, end record).

The OS adds `sc:cry`, `sc:legal`, `sc:schk`, `sc:guid`, `sc:md` on save; they are left alone. Not yet checked on hardware: that the calculator accepts a file with a written state (and, for an OS-saved file, with Luna-style CRC and sizes).

Tools: `cargo run --example dump -- in.tns` prints the state JSON; `cargo run --example inject -- in.tns state.json out.tns` writes one. Empty Lua tables read back as `[]`.

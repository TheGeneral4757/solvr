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
| `inbox` | list of Inbox items | PC adds, calc sets `opened` | What solvr-link sent |
| `link` | table | PC | See Link below |

## Settings

Every value is an option index (1-based) into the Settings screen list, except `explain` (boolean).

| Key | Options |
|---|---|
| `lineForm` | Slope-intercept, Standard, Point-slope |
| `numbers` | Fractions, Decimals |
| `explain` | false = Answer-key, true = Explain |
| `stepMode` | All at once, One at a time |
| `size` | Small, Normal, Large |
| `sysMethod` | Auto, Substitution, Elimination |
| `quadMethod` | Auto, Factor, Formula, Complete square |
| `places` | Auto, 0, 1, 2, 3, 4, 5, 6 |
| `work` | Paper, Compact |
| `arith` | Hide, Show |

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

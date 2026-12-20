# solvr-link

solvr-link is the PC side of Solvr. It talks to a TI-Nspire CX II plugged in over USB and does four jobs:

- **Back up** Solvr and its saved data to the PC, and put a backup back.
- **Install and update** `Solvr.tns` without losing history, settings, memory or the Inbox.
- **Send** notes, worked problems and files to the calculator.
- **Let an AI assistant help**, through an MCP server that can read your history and send you worked problems.

It comes as two programs: `solvr-link` (command line) and `solvr-link-mcp` (MCP server). Install them from the [latest release](https://github.com/TheGeneral4757/solvr/releases/latest); see [packaging/README.md](../packaging/README.md).

## Commands

Every command takes these options:

| Option | Does |
|---|---|
| `--json` | Print exactly one JSON value (errors become `{"error": "..."}` with exit code 1) |
| `--by james\|claude` | Who is acting, for the activity log (default `james`) |
| `--lib <folder>` | Where backups and the log are kept (default: `$SOLVR_LIB`, else the [library folder](#library-folder)) |
| `--version` | Version, author and license |

### Calculator

| Command | Does |
|---|---|
| `solvr-link info` | Calculator name, OS version, free and total storage |
| `solvr-link ls [dir]` | List a folder on the calculator (default `/`) |
| `solvr-link state` | Print Solvr's saved data (history, settings, Inbox, link fields) as JSON. Read-only. |
| `solvr-link stats` | Study stats: solved in total and this week, by topic, by solver and by week (last 8). `--json` gives the same as the MCP tool `study_stats`. Read-only. |

### Backups

| Command | Does |
|---|---|
| `solvr-link backup` | Copy `/Solvr.tns` and its saved data to the PC. If nothing changed since the last backup, no new copy is made and the calculator is not written to. Also writes "Last backup" and the free space onto the calculator, where About shows them. |
| `solvr-link backups` | List backups, oldest first |
| `solvr-link restore <name>` | Put a backup back on the calculator. The current copy is backed up first. Close Solvr on the calculator before restoring. |

### Install and update

| Command | Does |
|---|---|
| `solvr-link install <Solvr.tns>` | Install a build and carry over the saved data. Works on a calculator with no Solvr yet. |
| `solvr-link update --check` | Compare the calculator's Solvr with the latest GitHub release. If newer, the calculator shows "Update ready, plug in to install". Nothing is installed. |
| `solvr-link update` | Download the latest release and install it the same way as `install`. |

What an install does, in order:

1. Reads the saved data out of the calculator's current `Solvr.tns`.
2. Writes that data into the new build.
3. Checks there is room, and keeps the old copy at `/backup/Solvr.tns`.
4. Uploads the new build and reads it back to check it.
5. If anything fails, puts the old copy back.

Close Solvr on the calculator first: data you haven't saved (`ctrl` + `S`) is not carried over.

### Send

| Command | Does |
|---|---|
| `solvr-link send-note --title <t> --body <b> [--kind note\|problem]` | Add an item to Solvr's Inbox. The home screen shows "1 new in Inbox". The Inbox keeps the newest 50 items, each up to 4000 characters. |
| `solvr-link send <file> [--to <dir>] [--force]` | Upload any file. It never overwrites unless you pass `--force`. To replace `Solvr.tns`, use `install` instead (it keeps your data). |
| `solvr-link sent` | Files solvr-link has sent so far |
| `solvr-link doc <file.pdf> [--name <n>] [--out <dir>] [--remove-old]` | Turn a PDF into viewer documents and send them to `/Docs` (see [Document viewer](#document-viewer)). With `--out` the parts are written to that folder and no calculator is needed. |

solvr-link always leaves 2 MB free on the calculator and refuses a send that would go below that.

### Notes

Your notes live as plain Markdown in a folder on the PC (the master copy). Pick it with `--notes <folder>` or `$SOLVR_NOTES`; the default is `notes/` inside the library folder below. Put notes in subfolders named `math`, `science` (also `chem`, `bio`, `physics`), `earth`, `computer`; anything else is "other". Files starting with `.` (such as `.obsidian`) are ignored.

A note file:

```
---
title: Quadratics        (optional, else the first "# " line, else the file name)
kind: formulas           (optional: a formula sheet)
pinned: true             (optional)
---
# Quadratic formula
- Use **b^2-4ac** first
- [Solve one](solvr:quadratic)
```

Links like `[label](solvr:quadratic)` open that solver on the calculator (ids are in `docs/solver-catalog.md`).

| Command | Does |
|---|---|
| `solvr-link notes sync` | Copies the calculator's quick notes (typed on the calc, shown "unsynced") into the library as `<folder>/<id>.md`, then writes the whole library onto the calculator. Checks free space first and leaves 2 MB. Notes over the calculator's caps (80 notes, 3000 bytes each, 60000 in all) are skipped and listed, never cut. |
| `solvr-link notes list [--library]` | Notes on the calculator, or the files in the library |
| `solvr-link notes add --title <t> --body <markdown> [--folder math\|science\|earth\|computer\|other] [--pin] [--sheet] [--no-sync]` | Writes a new library file (never overwrites) and syncs it. |

Notes sent by `send-note` still go to the Inbox; the calculator's Notes screen has an Inbox row too.

### Log and info

| Command | Does |
|---|---|
| `solvr-link log [-n 20]` | Newest lines of the activity log: when, who (`james` or `claude`), what |
| `solvr-link about` | Author, license, repository |
| `solvr-link credits` | Every third-party part and its license |

## MCP server

`solvr-link-mcp` lets an MCP client such as Claude Code or Claude Desktop use the calculator. It runs over stdio. For Claude Code, add this to `.mcp.json`:

```json
{ "mcpServers": { "solvr-link": { "command": "solvr-link-mcp" } } }
```

| Tool | Does | Asks first? |
|---|---|---|
| `calc_info` | Name, OS, storage | No |
| `list_files` | List a calculator folder | No |
| `read_state` | Read history, settings and Inbox | No |
| `study_stats` | What was solved, by solver, topic and week, to suggest what to review | No |
| `send_note` | Put a note or worked problem in the Inbox | No |
| `send_file` | Upload a file (never overwrites) | No |
| `send_document` | Convert a PDF to viewer documents and send them to `/Docs` | **Yes** before `remove_old=true`: when the calculator is full it only lists what would be removed |
| `backup` | Back up Solvr to the PC | No |
| `list_backups` | List backups | No |
| `check_update` | Check for a newer release, mark "Update ready" | No |
| `read_log` | Read the activity log | No |
| `list_sent` | Files sent so far | No |
| `notes_list` | List notes on the calculator, or in the PC library | No |
| `notes_send` | Write a Markdown note into the library and sync it to the calculator (never overwrites) | No |
| `notes_sync` | Pull quick notes into the library and write the library onto the calculator | No |
| `install_update` | Install the latest release | **Yes**: without `confirm=true` it only describes what would happen |
| `restore_backup` | Put a backup back | **Yes**, the same way |

Everything the assistant does is logged as `claude`, and Inbox items it sends show "from claude".

## Document viewer

`solvr-link doc` turns a PDF into small standalone `.tns` documents that open on the calculator with their own viewer. They are separate from `Solvr.tns` and need no Solvr. Only PDF is accepted for now. For slides, export to PDF first; converting PowerPoint and similar through LibreOffice is a later add-on.

What is in a document:

| Part | Detail |
|---|---|
| Page images | Each page twice, as grayscale: "fit" (320 px wide, the whole page width on the 318x212 screen) and "zoom" (640 px wide, panned). Pages are rendered by [hayro](https://crates.io/crates/hayro), a pure-Rust PDF renderer, so there is nothing to install. |
| Text | Each page's text, where the PDF has any (scans have none). Taken with the pure-Rust `pdf-extract`. Up to 6000 characters a page. |
| Format | Gray levels packed to 4, 2 or 1 bits a pixel. The viewer expands only the part on screen to a TI image string (16 bit RGB555, top bit = drawn) and calls `image.new`. The viewer sets `platform.apilevel = "1.0"` because Solvr's own apilevel 2.4 expects an image resource there, not a string. |

Viewer keys (the viewer keeps to the Solvr rule: `esc` only goes back):

| Key | Does |
|---|---|
| Arrows | Scroll. Past the bottom or top edge of a page it moves to the next or previous page. Left and right pan when zoomed. In text view up and down scroll. |
| `tab` / `shift` + `tab` | Next / previous page |
| `+` / `-` | Zoom in / out (fit width and 2x) |
| `enter` | Switch between page and text view |
| `esc` | Text view back to page, zoom back to fit |

Big documents are split into parts (`name-1of3.tns`, `name-2of3.tns`, ...) because a `.tns` loads whole into memory. The footer shows the page number and, on the last page of a part, the name of the next part to open. A part holds pages until it reaches 3 MiB of page data or a 1.5 MiB file. If the document would need more than 8 parts, quality steps down: fit/zoom bits go 4/2, then 2/2, 2/1, 1/1. These limits are estimates. The real Lua memory limit and the largest script the calculator opens still need measuring on hardware.

Storage rules, the same as every upload: free space is read from the calculator first and a 2 MB reserve is kept. A document that is already on the calculator is never overwritten. When there is not enough room:

1. Nothing is sent and nothing is deleted. The reply is `status: needs_space` with `would_remove`: documents solvr-link sent earlier, oldest first, just enough to make room (`enough_if_removed` says whether that is enough).
2. Look at the list. Run again with `--remove-old` (MCP: `remove_old=true`, only after the user agrees).
3. Each file is copied to `removed/<date>/` in the [library folder](#library-folder) first, then deleted, then the new document is sent. Removals are in the activity log.

## Backup on plug-in

On Linux, a udev rule and a systemd user service run `solvr-link backup` a few seconds after you plug the calculator in, then show a desktop notification. Setup: [link/service/README.md](../link/service/README.md).

## Library folder

| System | Default |
|---|---|
| Linux | `~/.local/share/solvr-link` |
| Windows | `%APPDATA%\solvr-link` |

```
solvr-link/
  notes/                        the notes library (Markdown), unless --notes is given
  activity.log                  one line per action
  sent.json                     files sent to the calculator
  removed/                      copies of documents removed to make room
  backups/
    2026-12-19_1652/            one folder per changed backup
      Solvr.tns
      state.json                the saved data, readable
    latest/                     always the newest backup
```

## Updates from GitHub

`update` reads the latest release of `TheGeneral4757/solvr`. Set `GITHUB_TOKEN` if you hit GitHub's rate limit.

## Troubleshooting

| Problem | Try |
|---|---|
| Calculator not found | Check the cable and that the calculator is on. On Linux, `lsusb` should list `0451:e022`. |
| Access denied on Linux | Install the udev rule from `link/service/` (it gives your login user access), or run once with `sudo`. |
| Not found on Windows | Install the WinUSB driver for the calculator with Zadig, see [packaging/README.md](../packaging/README.md). |
| Install or restore seems to lose recent work | Save on the calculator (`ctrl` + `S`) and close Solvr before installing or restoring. |

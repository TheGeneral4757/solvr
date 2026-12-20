//! solvr-link command line. Thin layer over `ops`, which the MCP server shares.

pub mod ops;

use anyhow::Result;
use clap::{Parser, Subcommand};
use core_link::usb::Device;
use serde_json::Value;
use std::path::PathBuf;

#[derive(Parser, Debug)]
#[command(name = "solvr-link", about = "Backup, send and update for a TI-Nspire running Solvr", disable_version_flag = true)]
pub struct Cli {
    /// Library folder (default: $SOLVR_LIB, else the platform data dir + solvr-link)
    #[arg(long, global = true, env = "SOLVR_LIB")]
    pub lib: Option<PathBuf>,
    /// Notes library folder (default: $SOLVR_NOTES, else <lib>/notes). Plain Markdown, the master copy.
    #[arg(long, global = true)]
    pub notes: Option<PathBuf>,
    /// Print exactly one JSON value
    #[arg(long, global = true)]
    pub json: bool,
    /// Who is acting, for the activity log
    #[arg(long, global = true, default_value = "james", value_parser = ["james", "claude"])]
    pub by: String,
    /// Show the version and credits line
    #[arg(long)]
    pub version: bool,
    #[command(subcommand)]
    pub cmd: Option<Cmd>,
}

#[derive(Subcommand, Debug, Clone, PartialEq)]
pub enum Cmd {
    /// Calculator name, OS, free and total storage
    Info,
    /// List a calculator folder
    Ls { #[arg(default_value = "/")] dir: String },
    /// Print the saved state as JSON
    State,
    /// What was solved, by topic and week (study stats from the saved state)
    Stats,
    /// Back up /Solvr.tns and sync link fields
    Backup,
    /// List backups
    Backups,
    /// Put a backup back on the calculator
    Restore { name: String },
    /// Add an Inbox item
    SendNote {
        #[arg(long)] title: String,
        #[arg(long)] body: String,
        #[arg(long, default_value = "note", value_parser = ["note", "problem"])] kind: String,
    },
    /// Upload any file
    Send {
        file: PathBuf,
        #[arg(long, default_value = "/")] to: String,
        /// Overwrite a file that already exists on the calculator
        #[arg(long)] force: bool,
    },
    /// Files sent so far
    Sent,
    /// Convert a PDF into viewer .tns parts and send them to /Docs (or write them to --out)
    Doc {
        file: PathBuf,
        /// Name for the parts (default: the file name)
        #[arg(long)] name: Option<String>,
        /// Write the parts here instead of sending; no calculator needed
        #[arg(long)] out: Option<PathBuf>,
        /// When the calculator is full: back up and delete older documents sent by solvr-link to make room
        #[arg(long)] remove_old: bool,
    },
    /// Install a Solvr.tns, keeping the saved state
    Install { file: PathBuf },
    /// Install the latest release (or with --check only report and set "update ready")
    Update { #[arg(long)] check: bool },
    /// Show the activity log
    Log { #[arg(short = 'n', default_value_t = 20)] n: usize },
    /// Author, licence, repo
    About,
    /// Third-party parts and licences
    Credits,
    /// Notes: library folder of Markdown <-> the calculator
    Notes { #[command(subcommand)] sub: NotesCmd },
}

#[derive(Subcommand, Debug, Clone, PartialEq)]
pub enum NotesCmd {
    /// Pull the calculator's quick notes into the library, then write the library onto the calculator
    Sync,
    /// List notes on the calculator (or with --library, in the library folder)
    List { #[arg(long)] library: bool },
    /// Add a Markdown note to the library and sync it (unless --no-sync)
    Add {
        #[arg(long)] title: String,
        /// Markdown text (may start with "- ")
        #[arg(long, allow_hyphen_values = true)] body: String,
        #[arg(long, default_value = "other", value_parser = ["math", "science", "earth", "computer", "other"])] folder: String,
        #[arg(long)] pin: bool,
        /// A formula sheet: lines that link to solvers, like [Vertex](solvr:vertex)
        #[arg(long)] sheet: bool,
        #[arg(long)] no_sync: bool,
    },
}

fn lines(v: &Value, key: &str, f: impl Fn(&Value) -> String) -> String {
    v[key].as_array().map_or(String::new(), |a| a.iter().map(&f).collect::<Vec<_>>().join("\n"))
}

fn s(v: &Value) -> String {
    v.as_str().map_or(v.to_string(), String::from)
}

/// Short human text for a result.
pub fn human(cmd: &Cmd, v: &Value) -> String {
    match cmd {
        Cmd::Info => format!("{} (OS {}), {} of {} bytes free", s(&v["name"]), s(&v["os"]), v["free"], v["total"]),
        Cmd::Ls { .. } => lines(v, "entries", |e| format!("{}{}  {}", s(&e["name"]), if e["is_dir"] == true { "/" } else { "" }, e["size"])),
        Cmd::State => serde_json::to_string_pretty(v).unwrap(),
        Cmd::Stats => core_link::study::text(v),
        Cmd::Backup => format!("{} {} ({} bytes)", if v["created"] == true { "saved" } else { "unchanged, latest is" }, s(&v["name"]), v["bytes"]),
        Cmd::Backups => lines(v, "backups", s),
        Cmd::Restore { .. } => format!("restored {}", s(&v["restored"])),
        Cmd::SendNote { .. } => format!("sent {} {}", s(&v["kind"]), s(&v["id"])),
        Cmd::Send { .. } => format!("sent {} ({} bytes)", s(&v["path"]), v["size"]),
        Cmd::Sent => lines(v, "sent", |e| format!("{}  {}  {}  {}  {}", s(&e["date"]), s(&e["by"]), s(&e["path"]), e["size"], s(&e["name"]))),
        Cmd::Doc { .. } => {
            let parts = lines(v, "parts", |p| format!("  {} (pages {}-{}, {} bytes)", s(&p["name"]), p["first_page"], p["last_page"], p["size"]));
            match v["status"].as_str() {
                Some("needs_space") => format!(
                    "not enough room ({} bytes free, {} needed). Would remove, oldest first:\n{}\nRun again with --remove-old to back these up and remove them.",
                    v["free"], v["needed"], lines(v, "would_remove", |r| format!("  {} ({} bytes)", s(&r["path"]), r["size"])),
                ),
                st => format!("{} {} pages, {} bytes\n{parts}", st.unwrap_or("done"), v["pages"], v["bytes"]),
            }
        }
        Cmd::Install { .. } => format!("installed {} (was {}), state carried: {}", s(&v["new_version"]), s(&v["old_version"]), v["state_carried"]),
        Cmd::Update { .. } => match v["action"].as_str() {
            Some("installed") => format!("updated {} -> {}", s(&v["installed"]), s(&v["latest"])),
            Some(_) => format!("up to date ({})", s(&v["installed"])),
            None if v["newer"] == true => format!("update {} is ready (installed {}); the calculator now shows update ready", s(&v["latest"]), s(&v["installed"])),
            None => format!("up to date ({})", s(&v["installed"])),
        },
        Cmd::Log { .. } => lines(v, "lines", s),
        Cmd::About => ops::about_text(),
        Cmd::Notes { sub: NotesCmd::Sync } => format!(
            "sent {} notes ({} bytes), pulled {} quick notes{}",
            v["sent"], v["bytes"], v["pulled"].as_array().map_or(0, |a| a.len()),
            lines(v, "skipped", |e| format!("\nskipped {}: {}", s(&e["id"]), s(&e["why"])))
        ),
        Cmd::Notes { sub: NotesCmd::List { .. } } => lines(v, "notes", |n| {
            format!("{}{}{}  {}  {}", s(&n["id"]), if n["pinned"] == true { "  [pinned]" } else { "" }, if n["unsynced"] == true { "  [unsynced]" } else { "" }, s(&n["folder"]), s(&n["title"]))
        }),
        Cmd::Notes { sub: NotesCmd::Add { .. } } => format!("added {}{}", s(&v["id"]), if v["synced"] == true { ", synced to the calculator" } else { " (not synced)" }),
        Cmd::Credits => lines(v, "credits", |c| {
            format!("{} {}  {}  {}", s(&c["name"]), if c["version"].is_null() { String::new() } else { s(&c["version"]) }, s(&c["license"]), c["note"].as_str().unwrap_or(""))
        }),
    }
}

/// Run one command. `open` connects to the calculator and is only called for commands that need it.
pub fn execute(cli: &Cli, open: &dyn Fn() -> Result<Box<dyn Device>>) -> Result<(Cmd, Value)> {
    let cmd = match &cli.cmd {
        Some(c) => c,
        None => return Ok((Cmd::About, ops::about())),
    };
    let lib = cli.lib.clone().unwrap_or_else(ops::default_lib);
    std::fs::create_dir_all(&lib)?;
    let by = cli.by.as_str();
    let v = match cmd {
        Cmd::Backups => ops::backups(&lib)?,
        Cmd::Sent => ops::sent(&lib)?,
        Cmd::Log { n } => ops::read_log(&lib, *n)?,
        Cmd::About => ops::about(),
        Cmd::Credits => ops::credits(),
        Cmd::Doc { file, out: Some(out), .. } => ops::convert_doc(file, out)?,
        Cmd::Notes { sub } => {
            let nd = ops::notes_dir(&lib, cli.notes.as_deref());
            match sub {
                NotesCmd::Sync => ops::notes_sync(&lib, &nd, open()?.as_ref(), by)?,
                NotesCmd::List { library } => {
                    if *library { ops::notes_list(&nd, None, true)? } else { ops::notes_list(&nd, Some(open()?.as_ref()), false)? }
                }
                NotesCmd::Add { title, body, folder, pin, sheet, no_sync } => {
                    if *no_sync { ops::notes_add(&lib, &nd, None, folder, title, body, *pin, *sheet, by)? }
                    else { ops::notes_add(&lib, &nd, Some(open()?.as_ref()), folder, title, body, *pin, *sheet, by)? }
                }
            }
        }
        _ => {
            let dev = open()?;
            let dev = dev.as_ref();
            match cmd {
                Cmd::Info => ops::info(dev)?,
                Cmd::Ls { dir } => ops::ls(dev, dir)?,
                Cmd::State => ops::read_state(dev)?,
                Cmd::Stats => ops::study_stats(dev)?,
                Cmd::Backup => ops::backup(&lib, dev, by)?,
                Cmd::Restore { name } => ops::restore(&lib, dev, name, by)?,
                Cmd::SendNote { title, body, kind } => ops::send_note(&lib, dev, title, body, kind, by)?,
                Cmd::Send { file, to, force } => ops::send_file(&lib, dev, file, to, *force, by)?,
                Cmd::Doc { file, name, remove_old, .. } => ops::send_doc(&lib, dev, file, name.as_deref(), *remove_old, by)?,
                Cmd::Install { file } => ops::install(&lib, dev, file, by)?,
                Cmd::Update { check: true } => ops::check_update(&lib, dev, by)?,
                Cmd::Update { check: false } => ops::install_update(&lib, dev, by)?,
                _ => unreachable!(),
            }
        }
    };
    Ok((cmd.clone(), v))
}

//! solvr-link MCP server. Tools are thin wrappers over `solvr_cli::ops`; the actor in the log is "claude".

use anyhow::Result;
use core_link::usb::Device;
use rmcp::{
    handler::server::wrapper::Parameters,
    model::{CallToolResult, ContentBlock, ServerCapabilities, ServerConfig},
    tool, tool_handler, tool_router, ErrorData, ServerHandler,
};
use schemars::JsonSchema;
use serde::Deserialize;
use serde_json::Value;
use solvr_cli::ops;
use std::{path::PathBuf, sync::Arc};

const BY: &str = "claude";
type Open = Arc<dyn Fn() -> Result<Box<dyn Device>> + Send + Sync>;

#[derive(Clone)]
pub struct Server {
    lib: PathBuf,
    open: Open,
}

#[derive(Deserialize, JsonSchema)]
pub struct DirArg {
    /// Calculator folder, default "/"
    pub dir: Option<String>,
}
#[derive(Deserialize, JsonSchema)]
pub struct NoteArg {
    /// Short title shown in the Inbox list
    pub title: String,
    /// Plain text, up to 4000 characters
    pub body: String,
    /// "note" (default) or "problem"
    pub kind: Option<String>,
}
#[derive(Deserialize, JsonSchema)]
pub struct FileArg {
    /// Path of the file on this PC
    pub path: String,
    /// Calculator folder, default "/"
    pub dir: Option<String>,
}
#[derive(Deserialize, JsonSchema)]
pub struct DocArg {
    /// Path of the PDF on this PC
    pub path: String,
    /// Name for the parts (default: the file name)
    pub name: Option<String>,
    /// Only true after the user agreed to the removal list from a needs_space reply
    pub remove_old: Option<bool>,
}
#[derive(Deserialize, JsonSchema)]
pub struct RestoreArg {
    /// Backup folder name from list_backups, or "latest"
    pub name: String,
    /// Must be true to actually restore. False only describes what would happen.
    pub confirm: bool,
}
#[derive(Deserialize, JsonSchema)]
pub struct ConfirmArg {
    /// Must be true to actually install. False only describes what would happen.
    pub confirm: bool,
}
#[derive(Deserialize, JsonSchema)]
pub struct LogArg {
    /// How many of the newest lines, default 20
    pub n: Option<usize>,
}

#[derive(Deserialize, JsonSchema)]
pub struct NotesListArg {
    /// true: list the PC library folder instead of the calculator (needs no calculator)
    pub library: Option<bool>,
}
#[derive(Deserialize, JsonSchema)]
pub struct NotesAddArg {
    /// Note title
    pub title: String,
    /// Markdown: # headings, - bullets, 1. numbers, **bold**, [label](solvr:solver_id) links. Up to 3000 bytes.
    pub body: String,
    /// math, science, earth, computer or other (default other)
    pub folder: Option<String>,
    /// Pin it to the calculator's home screen
    pub pinned: Option<bool>,
    /// A formula sheet: lines that link to solvers
    pub sheet: Option<bool>,
    /// true: only write the library file, do not touch the calculator
    pub no_sync: Option<bool>,
}

fn reply(r: Result<Value>) -> Result<CallToolResult, ErrorData> {
    Ok(match r {
        Ok(v) => CallToolResult::success(vec![ContentBlock::text(v.to_string())]),
        Err(e) => CallToolResult::error(vec![ContentBlock::text(serde_json::json!({"error": format!("{e:#}")}).to_string())]),
    })
}

#[tool_router(vis = "pub")]
impl Server {
    pub fn new(lib: PathBuf, open: Open) -> Self {
        Server { lib, open }
    }

    /// Open the calculator on the calling thread (it is not Send) and run `f`.
    fn with_dev(&self, f: impl FnOnce(&dyn Device) -> Result<Value>) -> Result<CallToolResult, ErrorData> {
        reply((|| {
            std::fs::create_dir_all(&self.lib)?;
            let d = (self.open)()?;
            f(d.as_ref())
        })())
    }

    #[tool(description = "Calculator name, OS version, free and total storage in bytes.")]
    pub fn calc_info(&self) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::info(d))
    }

    #[tool(description = "List a folder on the calculator (default /).")]
    pub fn list_files(&self, Parameters(a): Parameters<DirArg>) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::ls(d, a.dir.as_deref().unwrap_or("/")))
    }

    #[tool(description = "Read the Solvr saved state (history, settings, Inbox, link fields) from the calculator. Read-only.")]
    pub fn read_state(&self) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::read_state(d))
    }

    #[tool(description = "Study stats from the calculator: problems solved in total and this ISO week, by solver, by topic (group) and by week (last 8). Read-only. Use it to suggest what to review or practise.")]
    pub fn study_stats(&self) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::study_stats(d))
    }

    #[tool(description = "Put a note or worked problem in the calculator's Inbox (written by claude). Safe to call without asking.")]
    pub fn send_note(&self, Parameters(a): Parameters<NoteArg>) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::send_note(&self.lib, d, &a.title, &a.body, a.kind.as_deref().unwrap_or("note"), BY))
    }

    #[tool(description = "Upload a file from this PC to a calculator folder. Never overwrites: fails if the file already exists there.")]
    pub fn send_file(&self, Parameters(a): Parameters<FileArg>) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::send_file(&self.lib, d, std::path::Path::new(&a.path), a.dir.as_deref().unwrap_or("/"), false, BY))
    }

    #[tool(description = "Convert a PDF into small viewer .tns documents (page images plus text, split into parts if big) and send them to /Docs on the calculator. Only PDF for now. Never deletes anything by itself: if the calculator is full it returns status needs_space with would_remove (older documents sent by solvr-link). Show that list to the user and only after they agree call again with remove_old=true, which backs the files up to the PC first and then removes them.")]
    pub fn send_document(&self, Parameters(a): Parameters<DocArg>) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::send_doc(&self.lib, d, std::path::Path::new(&a.path), a.name.as_deref(), a.remove_old.unwrap_or(false), BY))
    }

    #[tool(description = "Back up /Solvr.tns (with its saved state) to the PC and sync the link fields. Safe to call without asking.")]
    pub fn backup(&self) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::backup(&self.lib, d, BY))
    }

    #[tool(description = "List backups on the PC, oldest first.")]
    pub fn list_backups(&self) -> Result<CallToolResult, ErrorData> {
        reply(ops::backups(&self.lib))
    }

    #[tool(description = "Compare the calculator's Solvr with the latest GitHub release. If newer, marks 'update ready' on the calculator. Does not install.")]
    pub fn check_update(&self) -> Result<CallToolResult, ErrorData> {
        self.with_dev(|d| ops::check_update(&self.lib, d, BY))
    }

    #[tool(description = "Download the latest Solvr release and install it on the calculator, replacing /Solvr.tns (old copy goes to /backup, saved state is carried over). OVERWRITES a file on the calculator: you MUST ask the user first and only then call with confirm=true. With confirm=false it only describes what would happen.")]
    pub fn install_update(&self, Parameters(a): Parameters<ConfirmArg>) -> Result<CallToolResult, ErrorData> {
        if !a.confirm {
            return reply(Ok(serde_json::json!({"confirm_needed": true,
                "would": "download the latest release and replace /Solvr.tns on the calculator, keeping the old copy in /backup and carrying the saved state over"})));
        }
        self.with_dev(|d| ops::install_update(&self.lib, d, BY))
    }

    #[tool(description = "Put a backup back on the calculator, replacing /Solvr.tns (the current copy is backed up first). OVERWRITES a file on the calculator: you MUST ask the user first and only then call with confirm=true. With confirm=false it only describes what would happen.")]
    pub fn restore_backup(&self, Parameters(a): Parameters<RestoreArg>) -> Result<CallToolResult, ErrorData> {
        if !a.confirm {
            return reply(Ok(serde_json::json!({"confirm_needed": true,
                "would": format!("replace /Solvr.tns on the calculator with backup '{}' (current copy is saved as a new backup first)", a.name)})));
        }
        self.with_dev(|d| ops::restore(&self.lib, d, &a.name, BY))
    }

    #[tool(description = "List the user's notes: on the calculator (id, folder, title, pinned, unsynced), or with library=true the PC library folder. No note text.")]
    pub fn notes_list(&self, Parameters(a): Parameters<NotesListArg>) -> Result<CallToolResult, ErrorData> {
        let nd = ops::notes_dir(&self.lib, None);
        if a.library == Some(true) {
            return reply(ops::notes_list(&nd, None, true));
        }
        self.with_dev(|d| ops::notes_list(&nd, Some(d), false))
    }

    #[tool(description = "Send a Markdown note to the calculator's Notes: writes it into the PC notes library (never overwrites a note) and syncs it onto the calculator. Also pulls the calculator's quick notes into the library. Safe to call without asking.")]
    pub fn notes_send(&self, Parameters(a): Parameters<NotesAddArg>) -> Result<CallToolResult, ErrorData> {
        let nd = ops::notes_dir(&self.lib, None);
        let (f, pin, sheet) = (a.folder.as_deref().unwrap_or("other"), a.pinned == Some(true), a.sheet == Some(true));
        if a.no_sync == Some(true) {
            return reply(std::fs::create_dir_all(&self.lib).map_err(Into::into).and_then(|_| ops::notes_add(&self.lib, &nd, None, f, &a.title, &a.body, pin, sheet, BY)));
        }
        self.with_dev(|d| ops::notes_add(&self.lib, &nd, Some(d), f, &a.title, &a.body, pin, sheet, BY))
    }

    #[tool(description = "Pull the calculator's quick notes into the PC notes library as Markdown, then write the whole library onto the calculator. Safe to call without asking.")]
    pub fn notes_sync(&self) -> Result<CallToolResult, ErrorData> {
        let nd = ops::notes_dir(&self.lib, None);
        self.with_dev(|d| ops::notes_sync(&self.lib, &nd, d, BY))
    }

    #[tool(description = "Newest lines of the activity log (who did what, james or claude).")]
    pub fn read_log(&self, Parameters(a): Parameters<LogArg>) -> Result<CallToolResult, ErrorData> {
        reply(ops::read_log(&self.lib, a.n.unwrap_or(20)))
    }

    #[tool(description = "Files solvr-link has sent to the calculator.")]
    pub fn list_sent(&self) -> Result<CallToolResult, ErrorData> {
        reply(ops::sent(&self.lib))
    }
}

#[tool_handler]
impl ServerHandler for Server {
    fn get_info(&self) -> ServerConfig {
        ServerConfig::new(ServerCapabilities::builder().enable_tools().build())
            .with_instructions("Talk to the user's TI-Nspire running Solvr. Never call restore_backup or install_update with confirm=true, or send_document with remove_old=true, unless the user said yes.")
    }
}

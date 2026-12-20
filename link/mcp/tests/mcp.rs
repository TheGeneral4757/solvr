use core_link::usb::{Device, Entry, Info, MockDevice};
use rmcp::{handler::server::wrapper::Parameters, model::CallToolResult};
use serde_json::Value;
use solvr_mcp::*;
use std::sync::Arc;

struct Shared(Arc<MockDevice>);
impl Device for Shared {
    fn info(&self) -> anyhow::Result<Info> { self.0.info() }
    fn list(&self, d: &str) -> anyhow::Result<Vec<Entry>> { self.0.list(d) }
    fn download(&self, p: &str) -> anyhow::Result<Vec<u8>> { self.0.download(p) }
    fn upload(&self, p: &str, d: &[u8]) -> anyhow::Result<()> { self.0.upload(p, d) }
    fn mv(&self, a: &str, b: &str) -> anyhow::Result<()> { self.0.mv(a, b) }
    fn mkdir(&self, p: &str) -> anyhow::Result<()> { self.0.mkdir(p) }
    fn delete(&self, p: &str) -> anyhow::Result<()> { self.0.delete(p) }
}

fn setup() -> (tempfile::TempDir, Arc<MockDevice>, Server) {
    let dev = Arc::new(MockDevice::default());
    dev.upload("/Solvr.tns", include_bytes!("../../core/tests/fixtures/solvr-fresh.tns")).unwrap();
    let t = tempfile::tempdir().unwrap();
    let d = dev.clone();
    let s = Server::new(t.path().into(), Arc::new(move || Ok(Box::new(Shared(d.clone())))));
    (t, dev, s)
}

fn json(r: CallToolResult) -> (bool, Value) {
    let err = r.is_error == Some(true);
    let text = serde_json::to_value(&r.content[0]).unwrap()["text"].as_str().unwrap().to_string();
    (err, serde_json::from_str(&text).unwrap())
}

#[test]
fn lists_tools() {
    let names: Vec<String> = Server::tool_router().list_all().iter().map(|t| t.name.to_string()).collect();
    for n in ["calc_info", "list_files", "read_state", "send_note", "send_file", "backup", "list_backups",
        "check_update", "install_update", "restore_backup", "read_log", "list_sent", "study_stats", "send_document", "notes_list", "notes_send", "notes_sync"] {
        assert!(names.iter().any(|x| x == n), "missing {n}");
    }
    assert_eq!(names.len(), 17);
}

#[test]
fn read_state_and_send_note() {
    let (_t, _dev, s) = setup();
    let (e, v) = json(s.read_state().unwrap());
    assert!(!e && (v.is_null() || v.is_object()));
    let (e, v) = json(s.send_note(Parameters(NoteArg { title: "Hi".into(), body: "from claude".into(), kind: None })).unwrap());
    assert!(!e && v["title"] == "Hi");
    let (_, st) = json(s.read_state().unwrap());
    assert_eq!(st["inbox"][0]["by"], "claude");
    let (_, log) = json(s.read_log(Parameters(LogArg { n: None })).unwrap());
    assert!(log["lines"][0].as_str().unwrap().contains("claude  send-note"));
}

#[test]
fn study_stats_reads_zeros_on_a_fresh_save() {
    let (_t, _dev, s) = setup();
    let (e, v) = json(s.study_stats().unwrap());
    assert!(!e && v["total"] == 0 && v["weeks"].as_array().unwrap().is_empty());
}

#[test]
fn restore_needs_confirm() {
    let (_t, dev, s) = setup();
    let before = dev.download("/Solvr.tns").unwrap();
    json(s.backup().unwrap());
    json(s.send_note(Parameters(NoteArg { title: "x".into(), body: "y".into(), kind: None })).unwrap());
    let changed = dev.download("/Solvr.tns").unwrap();
    assert_ne!(before, changed);
    let (e, v) = json(s.restore_backup(Parameters(RestoreArg { name: "latest".into(), confirm: false })).unwrap());
    assert!(!e && v["confirm_needed"] == true);
    assert_eq!(dev.download("/Solvr.tns").unwrap(), changed);
    let (e, _) = json(s.install_update(Parameters(ConfirmArg { confirm: false })).unwrap());
    assert!(!e);
    let (e, v) = json(s.restore_backup(Parameters(RestoreArg { name: "latest".into(), confirm: true })).unwrap());
    assert!(!e && v["restored"] == "latest");
}

#[test]
fn send_file_never_overwrites() {
    let (t, _dev, s) = setup();
    let f = t.path().join("n.txt");
    std::fs::write(&f, "1").unwrap();
    let a = || FileArg { path: f.to_str().unwrap().into(), dir: None };
    assert!(!json(s.send_file(Parameters(a())).unwrap()).0);
    let (e, v) = json(s.send_file(Parameters(a())).unwrap());
    assert!(e && v["error"].as_str().unwrap().contains("already exists"));
}

#[test]
fn send_document_sends_pdf_and_never_removes_by_default() {
    let (_t, dev, s) = setup();
    let pdf = concat!(env!("CARGO_MANIFEST_DIR"), "/../cli/tests/fixtures/hello.pdf");
    let a = |r| DocArg { path: pdf.into(), name: None, remove_old: r };
    let (e, v) = json(s.send_document(Parameters(a(None))).unwrap());
    assert!(!e && v["status"] == "sent");
    assert!(dev.list("/Docs").unwrap().iter().any(|f| f.name == "hello.tns"));
}

#[test]
fn notes_tools() {
    let (_t, _dev, s) = setup();
    let (e, v) = json(s.notes_send(Parameters(NotesAddArg { title: "Idea".into(), body: "# Idea\n- one".into(), folder: Some("computer".into()), pinned: Some(true), sheet: None, no_sync: None })).unwrap());
    assert!(!e && v["id"] == "computer/idea" && v["synced"] == true, "{v}");
    let (e, v) = json(s.notes_list(Parameters(NotesListArg { library: None })).unwrap());
    assert!(!e && v["notes"][0]["title"] == "Idea" && v["source"] == "calculator");
    let (_, v) = json(s.notes_list(Parameters(NotesListArg { library: Some(true) })).unwrap());
    assert_eq!(v["source"], "library");
    let (e, v) = json(s.notes_sync().unwrap());
    assert!(!e && v["sent"] == 1);
    let (e, _) = json(s.notes_send(Parameters(NotesAddArg { title: "Idea".into(), body: "dup".into(), folder: Some("computer".into()), pinned: None, sheet: None, no_sync: None })).unwrap());
    assert!(e);
}

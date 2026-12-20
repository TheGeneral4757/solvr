use clap::Parser;
use core_link::usb::{Device, Entry, Info, MockDevice};
use serde_json::Value;
use solvr_cli::{execute, human, Cli, Cmd};
use std::sync::Arc;

const FIX: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../core/tests/fixtures/solvr-fresh.tns");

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

fn setup() -> (tempfile::TempDir, Arc<MockDevice>) {
    let dev = Arc::new(MockDevice::default());
    dev.upload("/Solvr.tns", &std::fs::read(FIX).unwrap()).unwrap();
    (tempfile::tempdir().unwrap(), dev)
}

fn run(lib: &std::path::Path, dev: &Arc<MockDevice>, args: &[&str]) -> anyhow::Result<(Cmd, Value)> {
    let mut a = vec!["solvr-link", "--json", "--lib", lib.to_str().unwrap()];
    a.extend(args);
    let cli = Cli::try_parse_from(a).unwrap();
    let d = dev.clone();
    execute(&cli, &move || Ok(Box::new(Shared(d.clone()))))
}

fn ok(lib: &std::path::Path, dev: &Arc<MockDevice>, args: &[&str]) -> Value {
    run(lib, dev, args).unwrap().1
}

#[test]
fn parsing() {
    let p = |a: &[&str]| Cli::try_parse_from([&["solvr-link"], a].concat());
    assert!(p(&["send", "f.tns", "--to", "/MyLib", "--force"]).is_ok());
    assert!(p(&["send-note", "--title", "t", "--body", "b", "--kind", "problem"]).is_ok());
    assert!(p(&["send-note", "--title", "t", "--body", "b", "--kind", "doc"]).is_err());
    assert!(p(&["update", "--check", "--json", "--by", "claude"]).is_ok());
    assert!(p(&["--by", "bob", "info"]).is_err());
    assert!(p(&["log", "-n", "5"]).is_ok());
    assert!(p(&["nonsense"]).is_err());
}

#[test]
fn stats_command() {
    let (t, dev) = setup();
    assert!(Cli::try_parse_from(["solvr-link", "stats"]).is_ok());
    let v = ok(t.path(), &dev, &["stats"]);
    assert_eq!(v["total"], 0);
    assert!(v["by_topic"].is_array() && v["weeks"].is_array() && v["current_week"].as_str().unwrap().contains("-W"));
}

#[test]
fn json_shapes() {
    let (t, dev) = setup();
    let l = t.path();
    let v = ok(l, &dev, &["info"]);
    assert!(v["name"].is_string() && v["os"].is_string() && v["free"].is_u64() && v["total"].is_u64());
    let v = ok(l, &dev, &["ls"]);
    assert_eq!(v["entries"][0]["name"], "Solvr.tns");
    assert!(ok(l, &dev, &["state"]).is_object() || ok(l, &dev, &["state"]).is_null());
    let v = ok(l, &dev, &["send-note", "--title", "Hi", "--body", "there", "--by", "claude"]);
    assert_eq!(v["title"], "Hi");
    let st = ok(l, &dev, &["state"]);
    assert_eq!(st["inbox"][0]["by"], "claude");
    assert_eq!(st["inbox"][0]["body"], "there");
    let v = ok(l, &dev, &["backup"]);
    assert_eq!(v["created"], true);
    assert_eq!(ok(l, &dev, &["backups"])["backups"].as_array().unwrap().len(), 1);
    assert_eq!(ok(l, &dev, &["restore", "latest"])["restored"], "latest");
    let log = ok(l, &dev, &["log", "-n", "10"]);
    let lines = log["lines"].as_array().unwrap();
    assert!(lines.iter().any(|x| x.as_str().unwrap().contains("send-note")));
    assert!(lines.iter().any(|x| x.as_str().unwrap().contains("claude")));
    assert!(ok(l, &dev, &["sent"])["sent"].as_array().unwrap().is_empty());
}

#[test]
fn send_never_overwrites_without_force() {
    let (t, dev) = setup();
    let l = t.path();
    let f = t.path().join("a.txt");
    std::fs::write(&f, "hello").unwrap();
    let v = ok(l, &dev, &["send", f.to_str().unwrap()]);
    assert_eq!(v["path"], "/a.txt");
    assert_eq!(dev.download("/a.txt").unwrap(), b"hello");
    std::fs::write(&f, "changed").unwrap();
    let e = run(l, &dev, &["send", f.to_str().unwrap()]).unwrap_err();
    assert!(e.to_string().contains("--force"));
    assert_eq!(dev.download("/a.txt").unwrap(), b"hello");
    ok(l, &dev, &["send", f.to_str().unwrap(), "--force"]);
    assert_eq!(dev.download("/a.txt").unwrap(), b"changed");
    assert_eq!(ok(l, &dev, &["sent"])["sent"].as_array().unwrap().len(), 2);
}

#[test]
fn about_credits_and_text() {
    let (t, dev) = setup();
    let a = ok(t.path(), &dev, &["about"]);
    assert_eq!(a["repo"], "github.com/TheGeneral4757/solvr");
    let c = ok(t.path(), &dev, &["credits"]);
    let names: Vec<_> = c["credits"].as_array().unwrap().iter().map(|x| x["name"].as_str().unwrap()).collect();
    for n in ["libnspire", "rusb", "des", "flate2", "ureq", "serde", "clap", "Luna"] {
        assert!(names.contains(&n), "{n}");
    }
    let (cmd, v) = run(t.path(), &dev, &["info"]).unwrap();
    assert!(human(&cmd, &v).contains("Mock CX II"));
}

const PDF: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/hello.pdf");

#[test]
fn doc_convert_local_and_send() {
    let (lib, dev) = setup();
    let out = lib.path().join("out");
    let v = ok(lib.path(), &dev, &["doc", PDF, "--out", out.to_str().unwrap()]);
    assert_eq!(v["status"], "converted");
    assert!(out.join("hello.tns").exists());
    let v = ok(lib.path(), &dev, &["doc", PDF]);
    assert_eq!(v["status"], "sent");
    assert_eq!(v["pages"], 1);
    assert!(dev.list("/Docs").unwrap().iter().any(|e| e.name == "hello.tns"));
    assert!(run(lib.path(), &dev, &["doc", PDF]).is_err(), "never overwrites");
    assert!(run(lib.path(), &dev, &["doc", "x.pptx"]).unwrap_err().to_string().contains("only PDF"));
    assert_eq!(ok(lib.path(), &dev, &["sent"])["sent"][0]["path"], "/Docs/hello.tns");
}

#[test]
fn doc_asks_before_removing_and_backs_up() {
    let lib = tempfile::tempdir().unwrap();
    let probe = std::fs::read(FIX).unwrap();
    let tight = Arc::new(MockDevice::new(core_link::storage::RESERVE + probe.len() as u64 + 8_000));
    tight.upload("/Solvr.tns", &probe).unwrap();
    assert_eq!(ok(lib.path(), &tight, &["doc", PDF, "--name", "a"])["status"], "sent");
    let v = ok(lib.path(), &tight, &["doc", PDF, "--name", "b"]);
    assert_eq!(v["status"], "needs_space");
    assert_eq!(v["would_remove"][0]["path"], "/Docs/a.tns");
    assert!(tight.list("/Docs").unwrap().iter().any(|e| e.name == "a.tns"), "nothing deleted without --remove-old");
    let v = ok(lib.path(), &tight, &["doc", PDF, "--name", "b", "--remove-old"]);
    assert_eq!(v["status"], "sent");
    assert_eq!(v["removed"][0], "/Docs/a.tns");
    let names: Vec<_> = tight.list("/Docs").unwrap().into_iter().map(|e| e.name).collect();
    assert_eq!(names, vec!["b.tns"]);
    let backups: Vec<_> = std::fs::read_dir(lib.path().join("removed")).unwrap().collect();
    assert_eq!(backups.len(), 1);
}

#[test]
fn notes_commands() {
    let (t, dev) = setup();
    let nd = t.path().join("lib-notes");
    let n = nd.to_str().unwrap();
    let v = ok(t.path(), &dev, &["--notes", n, "notes", "add", "--title", "Moles", "--body", "- n = m / M", "--folder", "science", "--pin"]);
    assert_eq!((v["id"].as_str(), v["synced"].as_bool()), (Some("science/moles"), Some(true)));
    assert!(run(t.path(), &dev, &["--notes", n, "notes", "add", "--title", "Moles", "--body", "x", "--folder", "science"]).is_err());
    let v = ok(t.path(), &dev, &["--notes", n, "notes", "list"]);
    assert_eq!((v["source"].as_str(), v["notes"][0]["pinned"].as_bool()), (Some("calculator"), Some(true)));
    let v = ok(t.path(), &dev, &["--notes", n, "notes", "list", "--library"]);
    assert_eq!(v["notes"][0]["title"], "Moles");
    let v = ok(t.path(), &dev, &["--notes", n, "notes", "sync"]);
    assert_eq!(v["sent"], 1);
    let v = ok(t.path(), &dev, &["--notes", n, "notes", "add", "--title", "Offline", "--body", "b", "--no-sync"]);
    assert_eq!(v["synced"], false);
    assert!(Cli::try_parse_from(["solvr-link", "notes", "add", "--title", "t", "--body", "b", "--folder", "art"]).is_err());
}

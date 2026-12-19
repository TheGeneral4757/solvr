// Credits table: versions from Cargo.lock, licenses from the crates' own Cargo.toml in the cargo registry.
use std::path::PathBuf;

const WANTED: &[&str] = &[
    "libnspire", "rusb", "des", "flate2", "ureq", "serde", "serde_json", "clap", "dirs", "chrono", "rmcp", "tokio",
];

fn main() {
    let lock = std::fs::read_to_string("../Cargo.lock").unwrap_or_default();
    let home = std::env::var("CARGO_HOME").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(std::env::var("HOME").unwrap_or_default()).join(".cargo")
    });
    let regs: Vec<PathBuf> = std::fs::read_dir(home.join("registry/src"))
        .map(|d| d.filter_map(|e| e.ok()).map(|e| e.path()).collect())
        .unwrap_or_default();
    let mut rows = String::new();
    for block in lock.split("[[package]]").skip(1) {
        let val = |k: &str| {
            block.lines().find_map(|l| l.strip_prefix(&format!("{k} = \""))).map(|v| v.trim_end_matches('"').to_string())
        };
        let (Some(name), Some(ver)) = (val("name"), val("version")) else { continue };
        if !WANTED.contains(&name.as_str()) {
            continue;
        }
        let lic = regs
            .iter()
            .find_map(|r| std::fs::read_to_string(r.join(format!("{name}-{ver}/Cargo.toml"))).ok())
            .and_then(|t| t.lines().find_map(|l| l.strip_prefix("license = \"").map(|v| v.trim_end_matches('"').to_string())))
            .unwrap_or_else(|| "see crate".into());
        rows += &format!("{name}\t{ver}\t{lic}\n");
    }
    let out = PathBuf::from(std::env::var("OUT_DIR").unwrap()).join("credits.txt");
    std::fs::write(out, rows).unwrap();
    println!("cargo:rerun-if-changed=../Cargo.lock");
}

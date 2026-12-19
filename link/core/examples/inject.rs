// cargo run --example inject -- <in.tns> <state.json> <out.tns>   writes state.json as the saved state
fn main() {
    let a: Vec<String> = std::env::args().collect();
    if a.len() != 4 {
        eprintln!("usage: inject <in.tns> <state.json> <out.tns>");
        std::process::exit(2);
    }
    let st = serde_json::from_slice(&std::fs::read(&a[2]).unwrap()).unwrap();
    std::fs::write(&a[3], core_link::tns::write_state(&std::fs::read(&a[1]).unwrap(), &st).unwrap()).unwrap();
}

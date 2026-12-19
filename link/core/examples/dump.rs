// cargo run --example dump -- <in.tns>   prints the saved state as JSON ("null" if none)
fn main() {
    let f = std::env::args().nth(1).expect("usage: dump <in.tns>");
    let s = core_link::tns::read_state(&std::fs::read(f).unwrap()).unwrap();
    println!("{}", serde_json::to_string_pretty(&s).unwrap());
}

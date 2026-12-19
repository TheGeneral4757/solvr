//! cargo run --example install -- <new Solvr.tns>: carry-over install to the connected calculator.
use core_link::{update, usb::Calc};

fn main() -> anyhow::Result<()> {
    let path = std::env::args().nth(1).expect("usage: install <Solvr.tns>");
    let r = update::install(&Calc::open()?, &std::fs::read(path)?)?;
    println!("{}", serde_json::to_string_pretty(&r)?);
    Ok(())
}

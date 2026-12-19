use rmcp::{transport::stdio, ServiceExt};
use solvr_mcp::Server;
use std::sync::Arc;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let lib = std::env::args().skip_while(|a| a != "--lib").nth(1).map(Into::into)
        .or_else(|| std::env::var_os("SOLVR_LIB").map(Into::into))
        .unwrap_or_else(solvr_cli::ops::default_lib);
    if std::env::args().any(|a| a == "--version") {
        println!("{}", solvr_cli::ops::about_text().replacen("solvr-link", "solvr-link-mcp", 1));
        return Ok(());
    }
    let s = Server::new(lib, Arc::new(|| Ok(Box::new(core_link::usb::Calc::open()?))));
    s.serve(stdio()).await?.waiting().await?;
    Ok(())
}

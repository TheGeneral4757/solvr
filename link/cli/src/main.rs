use clap::{CommandFactory, Parser};
use solvr_cli::{execute, human, ops, Cli, Cmd};

fn main() {
    let cli = Cli::parse();
    let res = if cli.version || cli.cmd.is_none() && cli.json {
        Ok((Cmd::About, ops::about()))
    } else if cli.cmd.is_none() {
        let _ = Cli::command().print_help();
        std::process::exit(2);
    } else {
        // Calc is opened here, on this thread, per command.
        execute(&cli, &|| Ok(Box::new(core_link::usb::Calc::open()?)))
    };
    match res {
        Ok((cmd, v)) if cli.json => {
            let _ = cmd;
            println!("{v}");
        }
        Ok((cmd, v)) => println!("{}", human(&cmd, &v)),
        Err(e) if cli.json => {
            println!("{}", serde_json::json!({"error": format!("{e:#}")}));
            std::process::exit(1);
        }
        Err(e) => {
            eprintln!("error: {e:#}");
            std::process::exit(1);
        }
    }
}

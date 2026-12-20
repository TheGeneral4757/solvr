# Backup on plug-in (Linux)

Plug the calculator in and Solvr backs itself up, with a desktop notification ("Solvr backed up", "Solvr unchanged since <date>", or the failure text).

| File | Does |
|---|---|
| `70-solvr-link.rules` | udev rule for USB 0451:e022: `uaccess` (your login user may open the device) and `systemd` tag + `SYSTEMD_USER_WANTS` |
| `solvr-link-backup.service` | user oneshot unit: waits 5 s, runs the wrapper |
| `solvr-link-backup.sh` | runs `solvr-link backup --json --by james` (up to 4 tries, 4 s apart), then `notify-send` |
| `install.sh` / `uninstall.sh` | copy or remove the above (the rule needs sudo; the script prints each step) |

## Setup

1. Build and put the CLI on your path: `cargo build --release --manifest-path link/Cargo.toml && cp link/target/release/solvr-link ~/.local/bin/`
2. `link/service/install.sh`
3. Unplug and replug the calculator.

Needs `notify-send` (libnotify). Check: `journalctl --user -u solvr-link-backup`.

## How it works

- The `systemd` tag makes the device a unit in the systemd managers; `SYSTEMD_USER_WANTS` adds a `Wants=` from that device unit to the user unit. The user manager sees the device when you are logged in; lingering is not needed.
- `uaccess` is applied by logind to the active seat session, so no group or root is needed to talk to the calculator.
- systemd acts on `Wants=` only when the device first becomes active. A calculator already plugged in at login is not backed up; replug it.
- The backup skips writing when nothing changed on the calculator.

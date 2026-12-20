#!/bin/sh
# Install the plug-in backup: udev rule (needs sudo) + user unit + wrapper script.
set -e
cd "$(dirname "$0")"
U=$HOME/.config/systemd/user
mkdir -p "$U" "$HOME/.local/bin"
echo "copy solvr-link-backup.sh -> ~/.local/bin"; install -m755 solvr-link-backup.sh "$HOME/.local/bin/"
echo "copy solvr-link-backup.service -> $U"; install -m644 solvr-link-backup.service "$U/"
echo "sudo: copy 70-solvr-link.rules -> /etc/udev/rules.d and reload udev"
sudo install -m644 70-solvr-link.rules /etc/udev/rules.d/
sudo udevadm control --reload
systemctl --user daemon-reload
command -v solvr-link >/dev/null || [ -x "$HOME/.local/bin/solvr-link" ] || [ -x "$HOME/.cargo/bin/solvr-link" ] ||
  echo "note: solvr-link is not installed yet: cp link/target/release/solvr-link ~/.local/bin/"
echo "done. Unplug and replug the calculator to test."

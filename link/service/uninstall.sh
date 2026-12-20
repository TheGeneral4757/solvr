#!/bin/sh
# Remove what install.sh added.
set -e
echo "remove user unit and wrapper"
rm -f "$HOME/.config/systemd/user/solvr-link-backup.service" "$HOME/.local/bin/solvr-link-backup.sh"
echo "sudo: remove /etc/udev/rules.d/70-solvr-link.rules and reload udev"
sudo rm -f /etc/udev/rules.d/70-solvr-link.rules
sudo udevadm control --reload
systemctl --user daemon-reload

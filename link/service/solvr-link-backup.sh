#!/bin/sh
# Run by solvr-link-backup.service: back up the calculator, then notify. Retries while it wakes up.
BIN=$(command -v solvr-link || true)
for p in "$HOME/.local/bin/solvr-link" "$HOME/.cargo/bin/solvr-link"; do
  [ -n "$BIN" ] || { [ -x "$p" ] && BIN=$p; }
done
note() { notify-send -a Solvr "$1" "$2" 2>/dev/null || true; }
[ -n "$BIN" ] || { note "Solvr backup failed" "solvr-link not found"; exit 1; }
i=0
while [ $i -lt 4 ]; do
  out=$("$BIN" backup --json --by james 2>&1)
  case $out in *'"error"'*) i=$((i + 1)); sleep 4;; *) break;; esac
done
field() { printf '%s' "$out" | grep -o "\"$1\":[^,}]*" | head -1 | cut -d: -f2- | tr -d '"'; }
case $out in
  *'"error"'*) note "Solvr backup failed" "$(field error)"; exit 1;;
  *'"created":true'*) note "Solvr backed up" "$(field name)";;
  *) note "Solvr unchanged" "Unchanged since $(field name)";;
esac

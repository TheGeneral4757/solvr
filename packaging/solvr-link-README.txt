solvr-link: PC side of Solvr for the TI-Nspire CX II CAS.

solvr-link      command line tool (backup, restore, install, send files, sync)
solvr-link-mcp  MCP server so Claude Code can use the same functions

Run `solvr-link --help` to start. Connect the calculator with a USB cable first.

Linux: needs libusb-1.0 installed, and a udev rule or sudo to open the USB device.
Windows: if the calculator cannot be opened, install a WinUSB driver for it
with Zadig (https://zadig.akeo.ie), then replug.

Licensed GPL-3.0, see LICENSE. Not affiliated with Texas Instruments.

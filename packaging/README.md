# Installing solvr-link

`solvr-link` (command line) and `solvr-link-mcp` (MCP server for Claude Code) talk to the calculator over USB. Both come from the same release as the Solvr `.tns`.

## Linux

Binary: download `solvr-link-linux-x86_64.tar.gz` from the GitHub release, unpack, put both files on your `PATH`. Needs `libusb-1.0` installed (`pacman -S libusb`, `apt install libusb-1.0-0`). If opening the device is refused, run once with sudo or add a udev rule for `0451:e022`.

AUR: `packaging/aur/PKGBUILD` builds `solvr-link` from the release source tarball with cargo (`makepkg -si`). Set the real checksum with `updpkgsums` once the release tag exists (it is `SKIP` now).

## Windows

Download `solvr-link-windows-x86_64.zip`, unzip, run `solvr-link.exe` from a terminal. Keep `libusb-1.0.dll` next to the two `.exe` files.

libusb on Windows can only open a device that uses the WinUSB (or libusbK / libusb-win32) driver. If solvr-link cannot find or open the calculator, install WinUSB for it with [Zadig](https://zadig.akeo.ie) (Options > List all devices, pick the TI-Nspire, driver WinUSB, Install), then replug. This follows the libusb Windows docs; it has not been tried on a real Windows PC yet.

## Release builds

`.github/workflows/release.yml` builds both on a `v*` tag and attaches the archives to the release. Windows is built with the GNU (MinGW) target because libnspire's C code uses GCC attributes that MSVC rejects.

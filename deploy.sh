#!/bin/sh
# Check, package and install Solvr.tns on the calculator with solvr-link: saved state is carried over,
# the old copy goes to /backup, the result is verified, and a failed install is rolled back.
set -e
cd "$(dirname "$0")"
./check.sh
./package.sh
cargo build --release --manifest-path link/Cargo.toml -q
link/target/release/solvr-link install dist/Solvr.tns

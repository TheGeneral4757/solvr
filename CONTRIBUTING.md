# Contributing

## Setup

- Solver and UI: `lua5.1`, `luac5.1`. Run `./check.sh` before every commit (test bank, math layout test, build, syntax check, UI test on a fake calculator). Luna is only needed to make the `.tns`.
- solvr-link: a Rust toolchain and `libusb-1.0-0-dev`. Run `cd link && cargo test`. Tests that use local calculator-saved files skip unless `SOLVR_LOCAL_FIXTURES` is set.

## Adding a solver

Follow [docs/adding-a-solver.md](docs/adding-a-solver.md). Every solver needs `example`, `form`, `formula` and `teach`, and self-checking cases in `test/bank.lua`. Run `lua5.1 tools/catalog.lua` afterwards.

## Style

- Small commits, each passing `./check.sh`. Short imperative subject line.
- Plain hyphens and straight quotes in docs. No em dashes.
- Step math is plain text; `why` lines stay short.

## Hardware testing

CI and the fake calculator cannot replace a real TI-Nspire CX II CAS. If you changed anything visible, say whether you tested on a real calculator or an emulator in the pull request. Releases are tagged only after a real-calculator test.

//! solvr-link core. Every feature lives here once; cli and mcp are thin front ends.
//! Saved-state layout: docs/state.md.

pub mod backup;
pub mod doc;
pub mod log;
pub mod notes;
pub mod state;
pub mod storage;
pub mod study;
pub mod tns;
pub mod update;
pub mod usb;

pub use anyhow::Result;
/// The on.save table as JSON (see docs/state.md).
pub type State = serde_json::Value;

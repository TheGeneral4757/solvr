//! USB to one TI-Nspire CX II through libnspire. Lane B.

use crate::Result;

#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct Entry {
    pub name: String,
    pub is_dir: bool,
    pub size: u64,
}

#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct Info {
    pub name: String,
    pub os: String,
    pub free: u64,
    pub total: u64,
}

/// Everything the rest of core needs from a calculator. `Calc` is the real one; tests use a mock.
pub trait Device {
    fn info(&self) -> Result<Info>;
    fn list(&self, dir: &str) -> Result<Vec<Entry>>;
    fn download(&self, path: &str) -> Result<Vec<u8>>;
    fn upload(&self, path: &str, data: &[u8]) -> Result<()>;
    fn mv(&self, from: &str, to: &str) -> Result<()>;
    fn mkdir(&self, path: &str) -> Result<()>;
    fn delete(&self, path: &str) -> Result<()>;
}

pub struct Calc;

impl Calc {
    /// The first connected calculator.
    pub fn open() -> Result<Calc> {
        todo!("lane B")
    }
}

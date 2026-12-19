//! Read and write Solvr.tns (Luna/TIMLP format, DES-XOR parts; keystream in ~/GitHub/Luna/luna.c).
//! Lane A.

use crate::{Result, State};

/// The saved on.save table, or None if the document was never saved with state.
pub fn read_state(_tns: &[u8]) -> Result<Option<State>> {
    todo!("lane A")
}

/// The same document with its saved state replaced by `state`.
pub fn write_state(_tns: &[u8], _state: &State) -> Result<Vec<u8>> {
    todo!("lane A")
}

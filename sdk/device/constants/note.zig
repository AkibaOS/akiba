//! Driver ELF Note Contract

pub const SECTION = ".note.akiba.driver";
pub const OWNER = "Akiba\x00";
pub const KIND: u32 = 1;
pub const ALIGNMENT: usize = 4;
pub const OWNER_BYTES = (OWNER.len + ALIGNMENT - 1) & ~(ALIGNMENT - 1);
pub const PAYLOAD_BYTES: usize = 16;
pub const MAX_PROGRAMS: usize = 128;
pub const MAX_NOTES_BYTES: usize = 4096;

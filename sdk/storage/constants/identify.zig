//! ATA Identify Fields And LBA Limit

pub const LBA_LIMIT: u64 = 1 << 48;
pub const FEATURES_OFFSET = 83 * 2;
pub const CAPACITY_OFFSET = 100 * 2;
pub const GEOMETRY_OFFSET = 106 * 2;
pub const WORD_VALID_MASK: u16 = 0xc000;
pub const WORD_VALID: u16 = 0x4000;
pub const LBA48: u16 = 1 << 10;
pub const LONG_LOGICAL_SECTOR: u16 = 1 << 12;

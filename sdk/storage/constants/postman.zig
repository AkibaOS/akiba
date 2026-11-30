//! Native Partition Relative Sector Service Wire

pub const VERSION: u64 = 1;
pub const SECTOR_BYTES = 512;
pub const READ: u64 = 0x414843490001;
pub const SECTOR: u64 = 0x414843490002;
pub const REFUSED: u64 = 0x414843490003;

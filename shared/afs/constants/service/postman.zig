//! Private Read Only AFS Service Letters

pub const TIMEOUT_TICKS: u64 = 1000;
pub const PATH_SEPARATOR = '/';

pub const LIST: u64 = 0x414653000001;
pub const STAT: u64 = 0x414653000002;
pub const READ: u64 = 0x414653000003;
pub const ENTRY: u64 = 0x414653000004;
pub const SIZE: u64 = 0x414653000005;
pub const DATA: u64 = 0x414653000006;
pub const END: u64 = 0x414653000007;
pub const MISSING: u64 = 0x414653000008;
pub const REFUSED: u64 = 0x414653000009;
pub const INVALID_UNIT: u64 = 0x41465300000a;

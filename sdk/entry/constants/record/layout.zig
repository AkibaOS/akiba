//! ABI Version And Launch Record Word Positions

pub const VERSION: u64 = 1;
pub const IDENTITY_LENGTH = @sizeOf(u64);
pub const PARAMETER_LENGTH = 2 * @sizeOf(u64);
pub const LAUNCHER_ID = 3 * @sizeOf(u64);
pub const HEADER_BYTES = 4 * @sizeOf(u64);

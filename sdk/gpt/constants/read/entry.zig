//! GPT Partition Entry Fields

pub const MINIMUM_BYTES: u32 = 128;
pub const STRIDE_ALIGNMENT: u32 = 8;
pub const TYPE_OFFSET = 0;
pub const IDENTITY_OFFSET = 16;
pub const FIRST_OFFSET = 32;
pub const LAST_OFFSET = 40;
pub const PREFIX_BYTES = LAST_OFFSET + @sizeOf(u64);

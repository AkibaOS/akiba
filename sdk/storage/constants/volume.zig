//! Native Volume Record Bounds

pub const GUID_BYTES: usize = 16;
pub const MINIMUM_BLOCK_BYTES: u32 = 512;
pub const NATIVE_PARTITION_GUID = [GUID_BYTES]u8{ 0x42, 0x49, 0x4b, 0x41, 0x46, 0x41, 0, 0x53, 0, 0, 0, 0, 0, 0, 0, 1 };

//! Independent EFI Whole Disk And Loaded Partition Paths

pub const PRIMARY_PREFIX = [_]u8{ 1, 1, 6, 0, 0, 5, 3, 18, 10, 0, 0, 0, 0, 0, 0, 0 };
pub const SECONDARY_PREFIX = [_]u8{ 1, 1, 6, 0, 0, 6, 3, 18, 10, 0, 0, 0, 0, 0, 0, 0 };
pub const END = [_]u8{ 0x7f, 0xff, 4, 0 };
pub const ESP_NODE = [_]u8{ 4, 1, 42, 0 } ++ [_]u8{0} ** 38;
pub const FILE_NODE = [_]u8{ 4, 4, 6, 0, 0, 0 };
pub const PRIMARY = PRIMARY_PREFIX ++ END;
pub const SECONDARY = SECONDARY_PREFIX ++ END;
pub const ESP = PRIMARY_PREFIX ++ ESP_NODE ++ END;
pub const FILE = PRIMARY_PREFIX ++ ESP_NODE ++ FILE_NODE ++ END;

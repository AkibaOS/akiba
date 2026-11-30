//! Independent ACPI Fixture Geometry And Checksum Fields

pub const BASE: u64 = 0x1000;
pub const BYTES: usize = 1024;
pub const RSDP = 0x10;
pub const ROOT = 0x60;
pub const FADT = 0x100;
pub const PREFIX_BYTES = 20;
pub const EXTENDED_BYTES = 36;
pub const LEGACY_SUM = 8;
pub const REVISION = 15;
pub const RSDT = 16;
pub const RSDP_LENGTH = 20;
pub const XSDT = 24;
pub const EXTENDED_SUM = 32;
pub const TABLE_HEADER = 36;
pub const TABLE_LENGTH = 4;
pub const TABLE_REVISION = 8;
pub const TABLE_SUM = 9;
pub const FADT_BYTES = 244;
pub const ARCHITECTURE = 109;
pub const I8042_FLAG: u16 = 2;

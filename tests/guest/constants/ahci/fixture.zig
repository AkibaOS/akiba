//! Independent Expected Controller Location In The Q35 Fixture

pub const RELOCATED_ADDRESS: u16 = 0x0030;
pub const KEYBOARD_CODE: u64 = 0x1000000;
pub const KEYBOARD_DATA: u64 = 0x1100000;
pub const KEYBOARD_STACK: u64 = 0x1200000;
pub const DISPLAY_CODE: u64 = 0x1300000;
pub const DISPLAY_DATA: u64 = 0x1400000;
pub const DISPLAY_STACK: u64 = 0x1500000;
pub const BUNDLE_CODE: u64 = 0x1a00000;
pub const BUNDLE_DATA: u64 = 0x1a01000;
pub const BUNDLE_REPLY: u64 = 0x1a02000;
pub const BUNDLE_STACK: u64 = 0x1a04000;
pub const INVENTORY_CODE: u64 = 0x1b00000;
pub const INVENTORY_DATA: u64 = 0x1b01000;
pub const INVENTORY_STACK: u64 = 0x1b04000;
pub const POLICY_CODE: u64 = 0x1c00000;
pub const POLICY_DATA: u64 = 0x1c01000;
pub const POLICY_STACK: u64 = 0x1c04000;
pub const BOOT_PORT: u8 = 0;
pub const LEGACY_DISPLAY_SERVICE: u64 = 22;
pub const LEGACY_AHCI_SERVICE: u64 = 16;
pub const ROLLBACK_CORE_CHILDREN: usize = 3;
pub const ROLLBACK_JOB_CHILDREN: usize = 4;

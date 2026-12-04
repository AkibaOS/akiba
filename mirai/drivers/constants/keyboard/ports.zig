//! Keyboard I/O Ports

pub const DATA: u16 = 0x60;
pub const STATUS: u16 = 0x64;
pub const COMMAND: u16 = STATUS;
pub const IRQ: u4 = 1;
pub const FIRST_PORT: u8 = 1;

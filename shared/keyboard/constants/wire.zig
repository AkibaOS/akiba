//! I8042 First Port Commands And Status Bits

pub const POLL_LIMIT: usize = 8192;
pub const NOT_PRESENT: u8 = 0xff;
pub const OUTPUT_FULL: u8 = 1 << 0;
pub const INPUT_FULL: u8 = 1 << 1;
pub const AUXILIARY: u8 = 1 << 5;
pub const OUTPUT_ERROR: u8 = (1 << 6) | (1 << 7);
pub const DISABLE_FIRST: u8 = 0xad;
pub const TEST_FIRST: u8 = 0xab;
pub const ENABLE_FIRST: u8 = 0xae;
pub const READ_CONFIGURATION: u8 = 0x20;
pub const WRITE_CONFIGURATION: u8 = 0x60;
pub const FIRST_INTERRUPT: u8 = 1 << 0;
pub const PORT_WORKING: u8 = 0;
pub const KEYBOARD_ECHO: u8 = 0xee;
pub const KEYBOARD_RESEND: u8 = 0xfe;
pub const ECHO_ATTEMPTS: usize = 2;

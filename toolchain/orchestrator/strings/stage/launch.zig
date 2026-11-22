//! Explicit Stock Launch Build Options

pub const QEMU = "qemu";
pub const QEMU_DESCRIPTION = "QEMU executable or PATH name";
pub const CODE = "firmware-code";
pub const CODE_DESCRIPTION = "UEFI code image override";
pub const VARS = "firmware-vars";
pub const VARS_DESCRIPTION = "Matching writable UEFI variables template";
pub const PORT = "qmp-port";
pub const PORT_DESCRIPTION = "Optional loopback QMP port";
pub const SERIAL = "serial-log";
pub const SERIAL_DESCRIPTION = "Optional serial capture file";
pub const NUMBER = "{d}";

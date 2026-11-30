//! Device ID Syntax Bounds And Provider Protocol Names

pub const ID_BYTES: usize = 32;
pub const PCI_HARDWARE_PREFIX = "pci.";
pub const PCI_HARDWARE_SEPARATOR: u8 = '.';
pub const PCI_HARDWARE_DIGITS: usize = 4;
pub const PCI_HARDWARE_FORMAT = PCI_HARDWARE_PREFIX ++ "{x:0>4}.{x:0>4}";
pub const PCI_CLASS_FORMAT = "pci.class.{x:0>6}";
pub const KEYBOARD = "keyboard";
pub const DISPLAY = "display";
pub const BLOCK = "block";

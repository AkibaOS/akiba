//! Bundle Manifest Vocabulary

pub const BUNDLE = "bundle";
pub const VERSION = "version";
pub const ABI = "abi";
pub const TYPE = "type";
pub const PROVIDES = "provides";
pub const MATCHES = "matches";

pub const CLI = "cli";
pub const GUI = "gui";
pub const SERVICE = "service";
pub const DRIVER = "driver";

pub const KEYBOARD = "keyboard";
pub const DISPLAY = "display";
pub const BLOCK = "block";
pub const PS2_KEYBOARD = "ps2.keyboard";
pub const FIRMWARE_FRAMEBUFFER = "firmware.framebuffer";
pub const PCI_AHCI = "pci.ahci";

pub const CLASSES = [_][]const u8{ CLI, GUI, SERVICE, DRIVER };
pub const INTERFACES = [_][]const u8{ KEYBOARD, DISPLAY, BLOCK };
pub const HARDWARE = [_][]const u8{ PS2_KEYBOARD, FIRMWARE_FRAMEBUFFER, PCI_AHCI };
pub const ROOT_FORMAT = BUNDLE ++ " " ++ VERSION ++ "={d} " ++ ABI ++ "={d} " ++ TYPE ++ "={s}";
pub const PROVIDES_FORMAT = "    " ++ PROVIDES ++ " {s} " ++ VERSION ++ "={d}\n";
pub const MATCHES_FORMAT = "    " ++ MATCHES ++ " \"{s}\"\n";
pub const EMPTY_FORMAT = "{s}\n";
pub const CHILDREN_FORMAT = "{s} {{\n{s}{s}}}\n";

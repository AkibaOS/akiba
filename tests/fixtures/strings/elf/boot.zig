//! Diagnostic Disk Only Persona ELF Unit Names

pub const ROOT = "tests";
pub const STACK = "bootstrap";
pub const UNIT = "fixture";
pub const MISSING = "missing";
pub const PARENTS = [_][]const u8{ ROOT, STACK };
pub const PATH = ROOT ++ "/" ++ STACK ++ "/" ++ UNIT;

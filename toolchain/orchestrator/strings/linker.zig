//! Native Diagnostic Linker Arguments

pub const LLD = "ld.lld";
pub const SHARED = "-shared";
pub const SYSV_HASH = "--hash-style=sysv";
pub const SONAME = "--soname";
pub const OUTPUT = "-o";
pub const PIE = "-pie";
pub const NATIVE = "--no-dynamic-linker";
pub const LINK_OPTION = "-z";
pub const EAGER = "now";
pub const ENTRY = "--entry";
pub const COLLECT_SECTIONS = "--gc-sections";
pub const STRIP_SYMBOLS = "--strip-all";
pub const NATIVE_PIE = [_][]const u8{ LLD, PIE, NATIVE, SYSV_HASH, COLLECT_SECTIONS, STRIP_SYMBOLS, LINK_OPTION, EAGER, ENTRY };

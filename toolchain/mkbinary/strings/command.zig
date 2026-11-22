//! Explicit Hosted Compiler Commands And File Identities

pub const BUILD = "build";
pub const PACK = "pack";
pub const INSPECT = "inspect";
pub const HELP = "--help";
pub const USAGE = "Usage:\n  mkbinary build <source.zig> <bundle.world> <id> <sdk-directory> <output-directory> [zig-path]\n  mkbinary pack <native-image> <bundle.world> <id> <output-directory>\n  mkbinary inspect <bundle-directory>\n";
pub const DEFAULT_BACKEND = "zig";
pub const OBJECT = "program.o";
pub const PAYLOAD = "payload";
pub const WORK = "work";
pub const TEMP_FORMAT = ".mkbinary-{x}";
pub const EMIT_FORMAT = "-femit-bin={s}";
pub const ROOT_FORMAT = "-Mroot={s}";
pub const BINARY_FORMAT = "-Mbinary={s}";
pub const SDK_FORMAT = "-Msdk={s}";
pub const DEPENDENCY = "--dep";
pub const BACKEND_OUTPUT = "{s}";
pub const PUBLISHED = "{s}\n";
pub const INSPECTED = "{s}: {s}, {s}\n";
pub const CLEANUP_FAILED = "mkbinary could not remove its temporary directory: {s}\n";

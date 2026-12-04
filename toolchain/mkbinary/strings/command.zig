//! Explicit Hosted Compiler Commands And File Identities

pub const BUILD = "build";
pub const PACK = "pack";
pub const INSPECT = "inspect";
pub const HELP = "--help";
pub const USAGE = "Usage:\n  mkbinary build <source.zig> <bundle.world> <id> <sdk-directory> <output-directory> [zig-path]\n  mkbinary pack <native-image> <bundle.world> <id> <output-directory>\n  mkbinary inspect <bundle-directory>\n";
pub const MANIFEST = "\nBundle header: bundle abi={d} type=<cli|service|driver>\nA driver declares its protocol in its ELF note and matches published properties in World.\n  matches source=pci vendor=\"8086\" device=\"2922\"\n  matches source=pci class=\"010601\"\n  matches source=i8042 port=1 kind=keyboard\n  matches source=uefi protocol=gop linear=true\nA line matches a complete published selector. Multiple lines are alternatives.\nCurrent SDK provider protocols:\n";
pub const PROVIDER_CONTRACT = "  {s} version {d}\n";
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

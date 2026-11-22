//! Linked Request Diagnostic Identity And Receipt Labels

pub const IDENTITY = "request-probe.akiba";
pub const INSTALLED_IDENTITY = "requestprobe";
pub const MISSING_INSTALLED = "missingprobe";
pub const INSTALLED_BINARY = "system/binaries/" ++ INSTALLED_IDENTITY ++ ".akiba/binary";
pub const INSTALLED_MANIFEST = "system/binaries/" ++ INSTALLED_IDENTITY ++ ".akiba/bundle.world";
pub const MANIFEST = "bundle version=1 abi=2 type=cli\n";
pub const GUI_IDENTITY = "guiprobe";
pub const GUI_BINARY = "system/binaries/" ++ GUI_IDENTITY ++ ".akiba/binary";
pub const GUI_MANIFEST = "system/binaries/" ++ GUI_IDENTITY ++ ".akiba/bundle.world";
pub const GUI_DESCRIPTION = "bundle version=1 abi=2 type=gui\n";
pub const KEYBOARD_IDENTITY = "keyboard";
pub const REFUSALS = "Weaver refuses malformed, wrong-class, unsupported GUI and unauthorized driver launches without publishing a Kata";
pub const INSTALLED_LIBRARY = "system/libraries/linked.lib";
pub const MISSING = "Persona Weaver finds no system library in the AFS catalog and never begins a draft";
pub const ROLLBACK = "Persona Weaver aborts after two allocated pages and a real refused provisioning copy";
pub const WRONG_LAUNCHER = "Mirai rejects a sealed launch record for a different requester without publishing a draft";
pub const OWNERSHIP = "authenticated Persona Weaver replies with the linked child owned by the requester";
pub const EXECUTION = "requester collects the linked child result including its sealed multi-page startup record";
pub const CACHE_REUSE = "Persona Weaver shares real linked library code but does not share writable library data";
pub const CACHE_REFUSE = "verified attach refuses changed bytes or incompatible protection and rolls back the draft";
pub const CACHE_EVICT = "explicit Weaver eviction preserves code still mapped by both linked children";
pub const CACHE_LAST = "both linked children execute after eviction and the final mapping reclaims their code";

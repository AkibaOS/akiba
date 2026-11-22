//! Executable Build Declaration Messages

pub const INVALID_ORDER = "Executable declarations must be unique and follow dependency order";
pub const DUPLICATE_INSTALL = "Executable declarations must not share an installed destination";
pub const INVALID_RECIPE = "Executable declaration has an unsupported type or incompatible native profile";
pub const MANIFEST_PATH = "{s}/{s}";
pub const OUT_OF_MEMORY = "Build artifact declarations ran out of memory";
pub const COMPILER_DESCRIPTION = "Build the hosted native executable and bundle tool";
pub const DESCRIPTION = "Build and install the declared native binaries";
pub const INSTALL = "Install {s}";
pub const INVALID_RESOURCE = "Resources must be ordinary files and directories";

//! Executable Build Declaration Messages

pub const INVALID_ORDER = "Executable declarations must be unique and follow dependency order";
pub const DUPLICATE_INSTALL = "Executable declarations must not share an installed destination";
pub const INVALID_RECIPE = "Executable declaration has an incompatible deployment destination or native profile";
pub const OUT_OF_MEMORY = "Build artifact declarations ran out of memory";
pub const COMPILER_DESCRIPTION = "Build the hosted native executable and bundle tool";
pub const DESCRIPTION = "Build and install the declared native binaries";

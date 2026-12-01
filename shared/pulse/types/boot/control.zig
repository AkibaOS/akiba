//! Initial Pulse Bootstrap Request Operations

pub const Operation = enum(u64) { Start, Confirm, Grow, StartupReady, StartupFailed };
pub const Failure = enum(u64) { Services, AfsBundle, Cleanup };
pub const Startup = union(enum) { Ready, Failed: Failure };

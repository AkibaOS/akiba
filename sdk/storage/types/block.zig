//! Assigned Block Device Description And Read Fields

const Call = @import("sdk").postman.types.call.Call;
const Result = @import("sdk").invocation.types.protocol.Result;

pub const Exchange = *const fn (*const Call, u64) Result;

pub const Read = extern struct {
    Sector: u64,
    Destination: u64,
};

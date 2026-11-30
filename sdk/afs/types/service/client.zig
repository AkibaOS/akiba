//! Authenticated AFS Client Transport

const Call = @import("sdk").postman.types.call.Call;
const Result = @import("sdk").invocation.types.protocol.Result;

pub const Client = struct {
    Endpoint: u64,
    Timeout: u64,
    Invoke: *const fn (*const Call, u64) Result,
};

pub const Reply = struct {
    Kind: u64,
    Length: usize,
};

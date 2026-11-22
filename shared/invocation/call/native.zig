//! Invoke Kernel Services With The Canonical Register Result

const native = @import("sdk").invocation.call.native;

const Result = @import("sdk").invocation.types.protocol.Result;
const Service = @import("shared").invocation.types.protocol.Service;

pub fn call(service: Service, first: u64, second: u64, third: u64, fourth: u64) Result {
    return native.raw(@intFromEnum(service), first, second, third, fourth);
}

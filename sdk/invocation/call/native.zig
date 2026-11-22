//! Invoke One Native Service Through The Shared Entry Object

const protocol = @import("sdk").invocation.types.protocol;

const Result = protocol.Result;
const Service = protocol.Service;

extern fn akiba_invoke(service: u64, first: u64, second: u64, third: u64, fourth: u64) callconv(.{ .x86_64_sysv = .{} }) Result;

pub fn raw(service: u64, first: u64, second: u64, third: u64, fourth: u64) Result {
    return akiba_invoke(service, first, second, third, fourth);
}

pub fn call(service: Service, first: u64, second: u64, third: u64, fourth: u64) Result {
    return raw(@intFromEnum(service), first, second, third, fourth);
}

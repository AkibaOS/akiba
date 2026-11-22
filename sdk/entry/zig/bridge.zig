//! Zig Main Binding For The Native Entry Object

const std = @import("std");

const binary = @import("binary");
const invoke = @import("sdk").invocation.call.native;
const record = @import("sdk").entry.record.local;

const Service = @import("sdk").invocation.types.protocol.Service;
const Status = @import("sdk").invocation.types.protocol.Status;

export fn akiba_dispatch(address: u64) callconv(.{ .x86_64_sysv = .{} }) noreturn {
    record.install(address);
    if (@TypeOf(binary.main()) == noreturn) {
        binary.main();
    } else {
        binary.main();
        terminate(.FinishThread, 0);
    }
}

pub const panic = std.debug.FullPanic(fault);

fn fault(_: []const u8, _: ?usize) noreturn {
    terminate(.Exit, @intFromEnum(Status.InvalidState));
}

fn terminate(service: Service, result: u64) noreturn {
    _ = invoke.call(service, result, 0, 0, 0);
    @trap();
}

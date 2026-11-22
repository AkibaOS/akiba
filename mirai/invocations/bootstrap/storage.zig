//! Validate Initial Storage Start And Confirmation Requests

const std = @import("std");

const afs = @import("mirai").bootstrap.storage.afs;
const ahci = @import("mirai").bootstrap.storage.ahci;
const provider = @import("mirai").bootstrap.storage.provider;

const Frame = @import("mirai").interrupts.types.frame.InterruptFrame;
const Operation = @import("shared").pulse.types.boot.storage.Operation;
const Status = @import("shared").invocation.types.protocol.Status;
const Thread = @import("mirai").thread.types.thread.Thread;

pub fn dispatch(caller: *Thread, frame: *Frame) void {
    const value = perform(caller, frame) catch |failure| {
        frame.RAX = @intFromEnum(switch (failure) {
            error.InvalidCaller, error.InvalidThread, error.UnsafeContext => Status.InvalidCaller,
            error.InvalidArgument => Status.InvalidArgument,
            error.InvalidTarget => Status.InvalidTarget,
            error.OutOfMemory => Status.NoResources,
            else => Status.InvalidState,
        });
        frame.RDX = 0;
        return;
    };
    frame.RAX = @intFromEnum(Status.Success);
    frame.RDX = value;
}

fn perform(caller: *Thread, frame: *const Frame) !u64 {
    const operation = std.enums.fromInt(Operation, frame.RDI) orelse return error.InvalidArgument;
    if (frame.R10 != 0 or (operation != .CheckAfsClient and frame.RDX != 0)) return error.InvalidArgument;
    return switch (operation) {
        .StartAhci => if (frame.RSI == 0) ahci.startAhci(caller) else error.InvalidArgument,
        .ConfirmAhci => ahci.confirmAhci(caller, frame.RSI),
        .StartAfs => afs.start(caller, frame.RSI),
        .ConfirmAfs => confirmed: {
            try afs.confirm(caller, frame.RSI);
            break :confirmed 0;
        },
        .CheckAfsClient => checked: {
            try provider.checkAfs(caller, frame.RSI, frame.RDX);
            break :checked 0;
        },
    };
}

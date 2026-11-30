//! Enumerate Device Facts For The Authorized Supervisor

const std = @import("std");

const copy = @import("mirai").user.copy.transfer;
const discover = @import("mirai").device.ahci.discover;
const kata = @import("mirai").kata;
const postman = @import("mirai").postman;
const registry = @import("mirai").device.instance.registry;

const Entry = @import("shared").device.types.inventory.Entry;
const Frame = @import("mirai").interrupts.types.frame.InterruptFrame;
const Operation = @import("shared").device.types.inventory.Operation;
const Status = @import("shared").invocation.types.protocol.Status;
const Thread = @import("mirai").thread.types.thread.Thread;

pub fn dispatch(caller: *Thread, frame: *Frame) void {
    const value = perform(caller, frame) catch |failure| {
        frame.RDX = 0;
        frame.RAX = @intFromEnum(switch (failure) {
            error.InvalidCaller, error.InvalidThread, error.UnsafeContext => Status.InvalidCaller,
            error.InvalidArgument => Status.InvalidArgument,
            error.InvalidTarget => Status.InvalidTarget,
            error.NotOwned, error.InvalidUserRange, error.InvalidAddress, error.InvalidOwnedMapping, error.SealedPage => Status.InvalidAddress,
            error.OutOfMemory, error.CapacityReached => Status.NoResources,
            else => Status.InvalidState,
        });
        return;
    };
    frame.RAX = @intFromEnum(Status.Success);
    frame.RDX = value;
}

fn perform(caller: *Thread, frame: *const Frame) !u64 {
    try postman.validate.current(caller);
    if (!kata.lifecycle.isPulse(caller.Owner)) return error.InvalidCaller;
    if (frame.R10 != @sizeOf(Entry)) return error.InvalidArgument;
    if (frame.RDI != @intFromEnum(Operation.Next)) return error.InvalidArgument;
    try discover.scan();
    return next(caller, frame.RSI, frame.RDX);
}

fn next(caller: *const Thread, after: u64, destination: u64) !u64 {
    const entry = (try registry.next(after)) orelse return 0;
    try copy.write(caller.Owner, destination, std.mem.asBytes(&entry));
    return entry.ID;
}

//! Start AFS And Verify The Installed Service Against Its Boot Payload

const std = @import("std");

const bundle = @import("shared").bundle.installed;
const install = @import("shared").location.strings.installed.paths;
const invoke = @import("shared").invocation.call.native;
const memory = @import("pulse").supervision.memory;
const pulse = @import("pulse").supervision.inbox;
const storage = @import("pulse").supervision.client.storage;

const Operation = @import("shared").pulse.types.boot.storage.Operation;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start(ahci: u64, expected: []const u8) u64 {
    const launched = invoke.call(.BootstrapStorage, @intFromEnum(Operation.StartAfs), ahci, 0, 0);
    if (launched.Status != @intFromEnum(Status.Success)) pulse.stop(launched.Status);
    if (launched.Value == 0 or !verified(launched.Value, expected)) pulse.stop(@intFromEnum(Status.InvalidReply));
    const confirmed = invoke.call(.BootstrapStorage, @intFromEnum(Operation.ConfirmAfs), launched.Value, 0, 0);
    if (confirmed.Status != @intFromEnum(Status.Success)) pulse.stop(confirmed.Status);
    return launched.Value;
}

fn verified(endpoint: u64, expected: []const u8) bool {
    const allocator = memory.allocator();
    var client = storage.client(endpoint);
    const active = bundle.resolve.open(bundle.source.fromAfs(&client), allocator, .SystemBinary, install.AFS_IDENTITY, expected.len) catch return false;
    defer allocator.free(active.Bytes);
    return active.Description.Type == .Service and std.mem.eql(u8, active.Bytes, expected);
}

//! Start AFS And Verify The Installed Service Against Its Boot Payload

const std = @import("std");

const bundle = @import("shared").bundle.installed;
const identity = @import("sdk").afs.strings.identity;
const invoke = @import("shared").invocation.call.native;
const memory = @import("pulse").supervision.memory;
const service = @import("pulse").supervision.client.service;
const storage = @import("pulse").supervision.client.storage;

const Operation = @import("shared").pulse.types.boot.storage.Operation;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start(ahci: u64, expected: []const u8) !u64 {
    const launched = invoke.call(.BootstrapStorage, @intFromEnum(Operation.StartAfs), ahci, 0, 0);
    if (launched.Status != @intFromEnum(Status.Success) or launched.Value == 0) return error.AfsStartRefused;
    if (!verified(launched.Value, expected)) return service.rollback(error.AfsServiceRejected, &.{launched.Value});
    const confirmed = invoke.call(.BootstrapStorage, @intFromEnum(Operation.ConfirmAfs), launched.Value, 0, 0);
    if (confirmed.Status != @intFromEnum(Status.Success)) return service.rollback(error.AfsHandshakeRefused, &.{launched.Value});
    return launched.Value;
}

fn verified(endpoint: u64, expected: []const u8) bool {
    const allocator = memory.allocator();
    var client = storage.client(endpoint);
    const active = bundle.resolve.open(bundle.source.fromAfs(&client), allocator, .SystemService, identity.IDENTITY, expected.len) catch return false;
    defer allocator.free(active.Bytes);
    return active.Description.Type == .Service and std.mem.eql(u8, active.Bytes, expected);
}

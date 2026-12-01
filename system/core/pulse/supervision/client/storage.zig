//! Read Pulse Configuration Through The Shared AFS Client

const std = @import("std");

const afs = @import("sdk").afs;
const limits = @import("pulse").world.constants.defaults;
const service = @import("pulse").supervision.client.service;

const Client = @import("sdk").afs.types.service.client.Client;

pub fn read(endpoint: u64, allocator: std.mem.Allocator, path: []const u8) ![]u8 {
    return (try afs.service.client.readWithin(client(endpoint), allocator, path, limits.MAX_WORLD_BYTES)) orelse error.WorldMissing;
}

pub fn client(endpoint: u64) Client {
    return .{ .Endpoint = endpoint, .Timeout = limits.TIMEOUT_TICKS, .Invoke = service.timedCall };
}

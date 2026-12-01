//! Adapt The Shared AFS Client To Weaver Owned Library Snapshots

const std = @import("std");

const afs = @import("sdk").afs;
const invoke = @import("shared").invocation.call.native;
const letters = afs.constants.service.postman;

const Call = @import("sdk").postman.types.call.Call;
const Client = @import("sdk").afs.types.service.client.Client;
const ReadError = @import("weaver").library.errors.library.ReadError;
const Result = @import("sdk").invocation.types.protocol.Result;
const Source = @import("weaver").library.types.source.Source;

pub fn source(afs_client: *const Client) Source {
    return .{ .Context = afs_client, .ReadFromOrigin = read };
}

fn read(context: *const anyopaque, allocator: std.mem.Allocator, parents: []const []const u8, unit: []const u8, maximum: usize) ReadError!?[]u8 {
    const afs_client: *const Client = @ptrCast(@alignCast(context));
    var path: std.ArrayList(u8) = .empty;
    defer path.deinit(allocator);
    for (parents) |parent| {
        try path.appendSlice(allocator, parent);
        try path.append(allocator, letters.PATH_SEPARATOR);
    }
    try path.appendSlice(allocator, unit);
    return afs.service.client.readWithin(afs_client.*, allocator, path.items, maximum) catch |failure| switch (failure) {
        error.OutOfMemory => error.OutOfMemory,
        error.TooLarge => error.ImageTooLarge,
        else => error.LibraryReadFailed,
    };
}

pub fn client(endpoint: u64) Client {
    return .{ .Endpoint = endpoint, .Timeout = letters.TIMEOUT_TICKS, .Invoke = exchange };
}

fn exchange(descriptor: *const Call, ticks: u64) Result {
    const result = invoke.call(.CallTimed, @intFromPtr(descriptor), ticks, 0, 0);
    return .{ .Status = result.Status, .Value = result.Value };
}

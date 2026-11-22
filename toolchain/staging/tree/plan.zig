//! Reject Ambiguous And Nonportable Artifact Destinations

const std = @import("std");

const bounds = @import("staging").constants.bounds;
const reserved = @import("shared").location.strings.installed.reserved;

const Entry = @import("staging").types.tree.plan.Entry;

pub fn check(allocator: std.mem.Allocator, arguments: []const []const u8) !void {
    if (arguments.len % 2 != 0) return error.InvalidArguments;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const owned = arena.allocator();
    var known: std.StringHashMapUnmanaged(Entry) = .empty;
    var index: usize = 0;
    while (index < arguments.len) : (index += 2) {
        const name = arguments[index];
        if (!validPath(name)) return error.InvalidStagePath;
        const directory = arguments[index + 1].len == 0;
        for (name, 0..) |byte, offset| {
            if (byte == '/') try record(owned, &known, name[0..offset], true);
        }
        try record(owned, &known, name, directory);
    }
}

pub fn validPath(path: []const u8) bool {
    if (path.len == 0 or path.len > bounds.PATH_BYTES) return false;
    var parts = std.mem.splitScalar(u8, path, '/');
    while (parts.next()) |part| {
        if (part.len == 0 or part.len > bounds.COMPONENT_BYTES or part[0] == '.' or part[part.len - 1] == '.') return false;
        for (part) |byte| switch (byte) {
            'a'...'z', 'A'...'Z', '0'...'9', '_', '-', '.' => {},
            else => return false,
        };
        const end = std.mem.indexOfScalar(u8, part, '.') orelse part.len;
        if (reservedName(part[0..end])) return false;
    }
    return true;
}

fn record(allocator: std.mem.Allocator, known: *std.StringHashMapUnmanaged(Entry), name: []const u8, directory: bool) !void {
    const folded = try allocator.alloc(u8, name.len);
    _ = std.ascii.lowerString(folded, name);
    const slot = try known.getOrPut(allocator, folded);
    if (slot.found_existing) {
        if (!directory or !slot.value_ptr.Directory or !std.mem.eql(u8, slot.value_ptr.Name, name)) return error.StageCollision;
    } else slot.value_ptr.* = .{ .Name = name, .Directory = directory };
}

fn reservedName(part: []const u8) bool {
    for (reserved.EXACT) |name| if (std.ascii.eqlIgnoreCase(part, name)) return true;
    for (reserved.NUMBERED) |prefix| {
        if (part.len == prefix.len + 1 and std.ascii.eqlIgnoreCase(part[0..prefix.len], prefix) and
            part[prefix.len] >= '1' and part[prefix.len] <= '9') return true;
    }
    return false;
}

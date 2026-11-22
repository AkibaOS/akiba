//! Enumerate Real Stage Members Before Descending Into Directories

const std = @import("std");

pub fn visit(allocator: std.mem.Allocator, root: []const u8, comptime check: anytype, context: anytype, comptime accept: anytype) !void {
    try check(root);
    var directory = try std.fs.cwd().openDir(root, .{ .iterate = true, .no_follow = true });
    defer directory.close();
    var path: std.ArrayList(u8) = .empty;
    defer path.deinit(allocator);
    try children(allocator, root, directory, &path, check, context, accept);
}

fn children(allocator: std.mem.Allocator, root: []const u8, directory: std.fs.Dir, path: *std.ArrayList(u8), comptime check: anytype, context: anytype, comptime accept: anytype) anyerror!void {
    var entries = directory.iterate();
    while (try entries.next()) |entry| {
        const previous = path.items.len;
        defer path.shrinkRetainingCapacity(previous);
        if (previous != 0) try path.append(allocator, '/');
        try path.appendSlice(allocator, entry.name);
        const absolute = try std.fs.path.join(allocator, &.{ root, path.items });
        defer allocator.free(absolute);
        if (absolute.len >= std.fs.max_path_bytes) return error.InvalidStagePath;
        try check(absolute);
        try accept(context, directory, entry, path.items);
        if (entry.kind == .directory) {
            var child = try directory.openDir(entry.name, .{ .iterate = true, .no_follow = true });
            defer child.close();
            try children(allocator, root, child, path, check, context, accept);
        }
    }
}

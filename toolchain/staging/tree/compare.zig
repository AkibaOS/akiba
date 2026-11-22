//! Compare Exact File Bytes And Directory Membership

const std = @import("std");

const bounds = @import("staging").constants.bounds;
const links = @import("staging").tree.links;

pub fn files(left_path: []const u8, right_path: []const u8) !bool {
    const cwd = std.fs.cwd();
    try links.ordinary(left_path);
    try links.ordinary(right_path);
    var left = try cwd.openFile(left_path, .{});
    defer left.close();
    var right = try cwd.openFile(right_path, .{});
    defer right.close();
    const first = try left.stat();
    const second = try right.stat();
    if (first.kind != .file or second.kind != .file) return error.InvalidStageSource;
    if (first.size != second.size) return false;
    var left_bytes: [bounds.COMPARE_BYTES]u8 = undefined;
    var right_bytes: [bounds.COMPARE_BYTES]u8 = undefined;
    while (true) {
        const length = try left.readAll(&left_bytes);
        if (try right.readAll(&right_bytes) != length or !std.mem.eql(u8, left_bytes[0..length], right_bytes[0..length])) return false;
        if (length < left_bytes.len) return true;
    }
}

pub fn trees(allocator: std.mem.Allocator, left_path: []const u8, right_path: []const u8) anyerror!bool {
    const cwd = std.fs.cwd();
    try links.ordinary(left_path);
    try links.ordinary(right_path);
    var left = try cwd.openDir(left_path, .{ .iterate = true, .no_follow = true });
    defer left.close();
    var right = try cwd.openDir(right_path, .{ .iterate = true, .no_follow = true });
    defer right.close();
    var expected = left.iterate();
    var count: usize = 0;
    while (try expected.next()) |entry| : (count += 1) {
        if (!(try includes(right, entry))) return false;
        const left_child = try std.fs.path.join(allocator, &.{ left_path, entry.name });
        defer allocator.free(left_child);
        const right_child = try std.fs.path.join(allocator, &.{ right_path, entry.name });
        defer allocator.free(right_child);
        switch (entry.kind) {
            .file => if (!try files(left_child, right_child)) return false,
            .directory => if (!try trees(allocator, left_child, right_child)) return false,
            else => return error.InvalidStageSource,
        }
    }
    var actual = right.iterate();
    while (try actual.next() != null) {
        if (count == 0) return false;
        count -= 1;
    }
    return count == 0;
}

fn includes(directory: std.fs.Dir, expected: std.fs.Dir.Entry) !bool {
    var entries = directory.iterate();
    while (try entries.next()) |entry| {
        if (std.mem.eql(u8, entry.name, expected.name)) return entry.kind == expected.kind;
    }
    return false;
}

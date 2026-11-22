//! Reject Link Metadata Without Opening Its Target

const builtin = @import("builtin");
const std = @import("std");

pub fn ordinary(path: []const u8) !void {
    if (builtin.os.tag == .windows) {
        const attributes = std.os.windows.GetFileAttributes(path) catch |failure| {
            if (failure == error.FileNotFound) return;
            return failure;
        };
        if (attributes & std.os.windows.FILE_ATTRIBUTE_REPARSE_POINT != 0) return error.UnsafeLink;
    } else {
        var target: [std.fs.max_path_bytes]u8 = undefined;
        _ = std.fs.cwd().readLink(path, &target) catch |failure| switch (failure) {
            error.FileNotFound, error.NotLink => return,
            else => return failure,
        };
        return error.UnsafeLink;
    }
}

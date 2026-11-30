//! Rename Owned Stage Directories With Bounded Windows Contention Handling

const builtin = @import("builtin");
const std = @import("std");

const bounds = @import("staging").constants.bounds;
const labels = @import("staging").strings.command;

pub fn move(parent: std.fs.Dir, source: []const u8, destination: []const u8, operation: []const u8) !void {
    const result = if (builtin.os.tag == .windows)
        windowsMove(parent, source, destination)
    else
        parent.rename(source, destination);
    result catch |failure| {
        std.debug.print(labels.MOVE_FAILED, .{ operation, source, destination, @errorName(failure) });
        return failure;
    };
}

fn windowsMove(parent: std.fs.Dir, source: []const u8, destination: []const u8) !void {
    const windows = std.os.windows;
    const old = try windows.sliceToPrefixedFileW(parent.fd, source);
    const new = try windows.sliceToPrefixedFileW(parent.fd, destination);
    var retries: usize = 0;
    while (true) {
        std.posix.renameatW(parent.fd, old.span(), parent.fd, new.span(), windows.FALSE) catch |failure| {
            const cause: anyerror = failure;
            if ((cause != error.AccessDenied and cause != error.FileBusy) or retries == bounds.MOVE_RETRIES) return failure;
            retries += 1;
            std.Thread.sleep(bounds.MOVE_DELAY_NS);
            continue;
        };
        return;
    }
}

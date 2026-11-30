//! Compile And Link Ordinary Zig Source Through The Exported SDK

const std = @import("std");

const compiler = @import("nativecompiler");
const labels = @import("mkbinary").strings.command;
const linker = @import("nativelinker");
const names = @import("nativenames");
const sdk = @import("nativesdk");

const Source = @import("mkbinary").types.request.Source;

pub fn build(allocator: std.mem.Allocator, source: Source, directory: []const u8) ![]const u8 {
    const cwd = std.fs.cwd();
    const input = try cwd.realpathAlloc(allocator, source.Path);
    const root = try cwd.realpathAlloc(allocator, source.Sdk);
    const zig = if (source.Backend) |path| try cwd.realpathAlloc(allocator, path) else labels.DEFAULT_BACKEND;
    const object = try std.fs.path.join(allocator, &.{ directory, labels.OBJECT });
    const payload = try std.fs.path.join(allocator, &.{ directory, labels.PAYLOAD });
    const bridge = try std.fs.path.join(allocator, &.{ root, sdk.ZIG_BINDING });
    const sdk_root = try std.fs.path.join(allocator, &.{ root, sdk.ROOT });
    const entry = try std.fs.path.join(allocator, &.{ root, sdk.ENTRY_OBJECT });

    const args = [_][]const u8{zig} ++ compiler.OBJECT_ARGS ++ [_][]const u8{
        try std.fmt.allocPrint(allocator, labels.EMIT_FORMAT, .{object}),
        labels.DEPENDENCY,
        names.MODULE_BINARY,
        labels.DEPENDENCY,
        names.MODULE_SDK,
        try std.fmt.allocPrint(allocator, labels.ROOT_FORMAT, .{bridge}),
        labels.DEPENDENCY,
        names.MODULE_PROJECT ++ "=" ++ names.MODULE_BINARY,
        labels.DEPENDENCY,
        names.MODULE_SDK,
        try std.fmt.allocPrint(allocator, labels.BINARY_FORMAT, .{input}),
        labels.DEPENDENCY,
        names.MODULE_SDK,
        try std.fmt.allocPrint(allocator, labels.SDK_FORMAT, .{sdk_root}),
    };
    try invoke(allocator, directory, &args);
    const link = [_][]const u8{zig} ++ linker.NATIVE_PIE ++ [_][]const u8{ names.ENTRY_BINARY, linker.OUTPUT, payload, object, entry };
    try invoke(allocator, directory, &link);
    return payload;
}

fn invoke(allocator: std.mem.Allocator, directory: []const u8, arguments: []const []const u8) !void {
    const result = try std.process.Child.run(.{ .allocator = allocator, .argv = arguments, .cwd = directory });
    defer allocator.free(result.stdout);
    defer allocator.free(result.stderr);
    if (result.term != .Exited or result.term.Exited != 0) {
        std.debug.print(labels.BACKEND_OUTPUT, .{result.stderr});
        return error.BackendFailed;
    }
}

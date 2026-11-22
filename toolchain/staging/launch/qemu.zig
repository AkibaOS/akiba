//! Own The Stock QEMU Process And Its Writable Firmware Copy

const std = @import("std");

const copy = @import("staging").tree.copy;
const firmware = @import("staging").launch.firmware;
const labels = @import("staging").strings.launch.options;

const Request = @import("staging").types.launch.configuration.Request;

pub fn run(allocator: std.mem.Allocator, request: Request) !void {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const owned = arena.allocator();
    const cwd = std.fs.cwd();
    const image = try cwd.realpathAlloc(owned, request.Image);
    const executable = try firmware.executable(owned, request.Qemu);
    const config = try firmware.find(owned, executable, request.Code, request.Vars);
    const root = std.fs.path.dirname(image) orelse return error.InvalidImagePath;
    var parent = try cwd.openDir(root, .{ .no_follow = true });
    defer parent.close();
    const scratch = try copy.reserve(owned, parent);
    defer copy.remove(parent, scratch);
    try validDrivePath(image);
    try validDrivePath(config.Code);
    var args: std.ArrayList([]const u8) = .empty;
    try args.append(owned, executable);
    try args.appendSlice(owned, &labels.FLAGS);
    try args.appendSlice(owned, &.{ labels.DRIVE, try std.fmt.allocPrint(owned, labels.CODE, .{config.Code}) });
    if (config.Vars) |source| {
        const variables = try std.fs.path.join(owned, &.{ root, scratch, labels.TEMPORARY_VARS });
        try validDrivePath(variables);
        try cwd.copyFile(source, cwd, variables, .{});
        try args.appendSlice(owned, &.{ labels.DRIVE, try std.fmt.allocPrint(owned, labels.VARS, .{variables}) });
    }
    const serial = if (request.Serial.len != 0) try std.fmt.allocPrint(owned, labels.SERIAL_FILE, .{request.Serial}) else labels.STDIO;
    try args.appendSlice(owned, &.{ labels.DRIVE, try std.fmt.allocPrint(owned, labels.DISK, .{image}), labels.SERIAL, serial });
    if (request.Port != 0) try args.appendSlice(owned, &.{ labels.QMP, try std.fmt.allocPrint(owned, labels.QMP_ADDRESS, .{request.Port}) });
    try args.appendSlice(owned, request.Extra);
    var child = std.process.Child.init(args.items, owned);
    child.stdin_behavior = .Inherit;
    child.stdout_behavior = .Inherit;
    child.stderr_behavior = .Inherit;
    try child.spawn();
    const result = child.wait() catch |failure| {
        _ = child.kill() catch {};
        return failure;
    };
    if (result != .Exited or result.Exited != 0) return error.QemuFailed;
}

fn validDrivePath(path: []const u8) !void {
    if (std.mem.indexOfScalar(u8, path, ',') != null) return error.InvalidDrivePath;
}

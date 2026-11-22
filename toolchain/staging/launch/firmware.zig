//! Find Explicit Or Installed UEFI Firmware Media

const builtin = @import("builtin");
const std = @import("std");

const labels = @import("staging").strings.launch.options;

const Firmware = @import("staging").types.launch.configuration.Firmware;

pub fn executable(allocator: std.mem.Allocator, name: []const u8) ![]const u8 {
    const cwd = std.fs.cwd();
    if (std.fs.path.dirname(name) != null) return cwd.realpathAlloc(allocator, name);
    const search = try std.process.getEnvVarOwned(allocator, labels.PATH_ENV);
    var directories = std.mem.splitScalar(u8, search, std.fs.path.delimiter);
    while (directories.next()) |raw| {
        const root = std.mem.trim(u8, raw, "\"");
        if (root.len == 0) continue;
        const candidate = try std.fs.path.join(allocator, &.{ root, name });
        if (isFile(candidate)) return cwd.realpathAlloc(allocator, candidate);
    }
    return error.QemuNotFound;
}

pub fn find(allocator: std.mem.Allocator, qemu: []const u8, code_arg: []const u8, vars_arg: []const u8) !Firmware {
    const cwd = std.fs.cwd();
    const code = if (code_arg.len != 0) code_arg else try environment(allocator, labels.CODE_ENV);
    const vars = if (vars_arg.len != 0) vars_arg else try environment(allocator, labels.VARS_ENV);
    if (code.len != 0) {
        if ((builtin.os.tag == .windows and vars.len == 0) or !isFile(code) or (vars.len != 0 and !isFile(vars))) return error.InvalidFirmware;
        return .{ .Code = try cwd.realpathAlloc(allocator, code), .Vars = if (vars.len == 0) null else try cwd.realpathAlloc(allocator, vars) };
    }
    if (vars.len != 0) return error.InvalidFirmware;
    const directory = std.fs.path.dirname(qemu) orelse return error.QemuNotFound;
    for ([_][]const u8{ labels.QEMU_SHARE, labels.ADJACENT_SHARE }) |relative| {
        const root = try std.fs.path.join(allocator, &.{ directory, relative });
        if (try inDirectory(allocator, root)) |pair| return pair;
    }
    if (builtin.os.tag == .windows) {
        const profile = try environment(allocator, labels.PROFILE_ENV);
        if (profile.len != 0) {
            const root = try std.fs.path.join(allocator, &.{ profile, labels.SCOOP_SHARE });
            if (try inDirectory(allocator, root)) |pair| return pair;
        }
    } else {
        for (labels.DEFAULT_FIRMWARE_DIRS) |root| if (try inDirectory(allocator, root)) |pair| return pair;
    }
    return error.FirmwareNotFound;
}

fn inDirectory(allocator: std.mem.Allocator, root: []const u8) !?Firmware {
    for (labels.FIRMWARE_PAIRS) |names| {
        const code = try std.fs.path.join(allocator, &.{ root, names[0] });
        const vars = try std.fs.path.join(allocator, &.{ root, names[1] });
        if (!isFile(code)) continue;
        if (isFile(vars)) return .{ .Code = code, .Vars = vars };
        if (builtin.os.tag != .windows) return .{ .Code = code, .Vars = null };
    }
    if (builtin.os.tag != .windows) {
        const code = try std.fs.path.join(allocator, &.{ root, labels.SINGLE_FIRMWARE });
        if (isFile(code)) return .{ .Code = code, .Vars = null };
    }
    return null;
}

fn environment(allocator: std.mem.Allocator, name: []const u8) ![]const u8 {
    return std.process.getEnvVarOwned(allocator, name) catch |failure| switch (failure) {
        error.EnvironmentVariableNotFound => &.{},
        else => failure,
    };
}

fn isFile(path: []const u8) bool {
    const info = std.fs.cwd().statFile(path) catch return false;
    return info.kind == .file;
}

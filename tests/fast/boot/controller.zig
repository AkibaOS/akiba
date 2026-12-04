//! Exercise PS2 Port Discovery From Scripted Controller Responses

const std = @import("std");

const probe = @import("shared").keyboard.controller.probe;
const wire = @import("shared").keyboard.constants.wire;

const Fixture = @import("tests").fast.types.boot.controller.Fixture;
const Source = @import("shared").keyboard.types.io.Source;

pub fn claimsAndProbe() !void {
    var fixture: Fixture = .{};
    try std.testing.expect(!probe.start(false, source(&fixture)));
    try std.testing.expectEqual(@as(usize, 0), fixture.StatusReads);
    try std.testing.expectEqual(@as(usize, 0), fixture.CommandCount);
    fixture.Absent = true;
    try std.testing.expect(!probe.start(true, source(&fixture)));
    try std.testing.expectEqual(@as(usize, 0), fixture.CommandCount);
    fixture = .{ .Busy = true };
    try std.testing.expect(!probe.start(true, source(&fixture)));
    try std.testing.expectEqual(wire.POLL_LIMIT, fixture.StatusReads);
    try std.testing.expectEqual(@as(usize, 0), fixture.CommandCount);
    fixture = .{ .PortReply = null };
    try std.testing.expect(!probe.start(true, source(&fixture)));
    try std.testing.expectEqualSlices(u8, &.{ 0xad, 0xab }, fixture.Commands[0..fixture.CommandCount]);
    try std.testing.expect(fixture.Written == null);
}

pub fn requiresKeyboard() !void {
    var fixture: Fixture = .{};
    try std.testing.expect(!probe.start(true, source(&fixture)));
    try std.testing.expect(fixture.Written == null);
}

pub fn workingPort() !void {
    var fixture: Fixture = .{ .Pending = 0x1e, .KeyboardReply = 0xee, .Resend = true };
    try std.testing.expect(probe.start(true, source(&fixture)));
    try std.testing.expectEqual(@as(usize, 6), fixture.DataReads);
    try std.testing.expectEqualSlices(u8, &.{ 0xad, 0xab, 0xae, 0xad, 0x20, 0x60, 0xae }, fixture.Commands[0..fixture.CommandCount]);
    try std.testing.expectEqual(@as(?u8, 0x47), fixture.Written);
    fixture = .{ .PortReply = 1 };
    try std.testing.expect(!probe.start(true, source(&fixture)));
    try std.testing.expectEqualSlices(u8, &.{ 0xad, 0xab }, fixture.Commands[0..fixture.CommandCount]);
    try std.testing.expect(fixture.Written == null);
}

fn source(fixture: *Fixture) Source {
    return .{ .Context = fixture, .Status = status, .Read = read, .Command = command, .Write = write };
}

fn status(context: ?*anyopaque) u8 {
    const fixture: *Fixture = @ptrCast(@alignCast(context.?));
    fixture.StatusReads += 1;
    if (fixture.Absent) return 0xff;
    if (fixture.Busy) return 2;
    return if (fixture.Pending != null) 1 else 0;
}

fn read(context: ?*anyopaque) u8 {
    const fixture: *Fixture = @ptrCast(@alignCast(context.?));
    fixture.DataReads += 1;
    const reply = fixture.Pending.?;
    fixture.Pending = fixture.Following;
    fixture.Following = null;
    return reply;
}

fn command(context: ?*anyopaque, value: u8) void {
    const fixture: *Fixture = @ptrCast(@alignCast(context.?));
    fixture.Commands[fixture.CommandCount] = value;
    fixture.CommandCount += 1;
    switch (value) {
        wire.DISABLE_FIRST => fixture.Enabled = false,
        wire.ENABLE_FIRST => fixture.Enabled = true,
        wire.TEST_FIRST => fixture.Pending = fixture.PortReply,
        wire.READ_CONFIGURATION => {
            if (fixture.Enabled) {
                fixture.Pending = 0x1e;
                fixture.Following = fixture.Configuration;
            } else fixture.Pending = fixture.Configuration;
        },
        else => {},
    }
}

fn write(context: ?*anyopaque, value: u8) void {
    const fixture: *Fixture = @ptrCast(@alignCast(context.?));
    if (fixture.Commands[fixture.CommandCount - 1] == wire.WRITE_CONFIGURATION) {
        fixture.Written = value;
    } else if (value == wire.KEYBOARD_ECHO and fixture.Enabled) {
        if (fixture.Resend) {
            fixture.Resend = false;
            fixture.Pending = 0x1e;
            fixture.Following = wire.KEYBOARD_RESEND;
        } else fixture.Pending = fixture.KeyboardReply;
    }
}

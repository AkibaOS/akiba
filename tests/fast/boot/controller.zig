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

pub fn workingPort() !void {
    var fixture: Fixture = .{ .Pending = 0x1e };
    try std.testing.expect(probe.start(true, source(&fixture)));
    try std.testing.expectEqual(@as(usize, 3), fixture.DataReads);
    try std.testing.expectEqualSlices(u8, &.{ 0xad, 0xab, 0x20, 0x60, 0xae }, fixture.Commands[0..fixture.CommandCount]);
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
    fixture.Pending = null;
    return reply;
}

fn command(context: ?*anyopaque, value: u8) void {
    const fixture: *Fixture = @ptrCast(@alignCast(context.?));
    fixture.Commands[fixture.CommandCount] = value;
    fixture.CommandCount += 1;
    switch (value) {
        0xab => fixture.Pending = fixture.PortReply,
        0x20 => fixture.Pending = fixture.Configuration,
        else => {},
    }
}

fn write(context: ?*anyopaque, value: u8) void {
    const fixture: *Fixture = @ptrCast(@alignCast(context.?));
    fixture.Written = value;
}

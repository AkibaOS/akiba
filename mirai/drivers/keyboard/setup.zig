//! Probe The Legacy Controller Before Publishing The Input Instance

const handler = @import("mirai").drivers.keyboard.handler;
const io = @import("asm").io.port;
const ports = @import("mirai").drivers.constants.keyboard.ports;
const probe = @import("shared").keyboard.controller.probe;

pub fn start(advertised: bool) bool {
    if (!probe.start(advertised, .{ .Status = status, .Read = read, .Command = command, .Write = write })) return false;
    handler.register();
    return true;
}

fn status(_: ?*anyopaque) u8 {
    return io.readByte(ports.STATUS);
}

fn read(_: ?*anyopaque) u8 {
    return io.readByte(ports.DATA);
}

fn command(_: ?*anyopaque, value: u8) void {
    io.writeByte(ports.COMMAND, value);
}

fn write(_: ?*anyopaque, value: u8) void {
    io.writeByte(ports.DATA, value);
}

//! Keyboard IRQ Handler

const cancellation = if (options.GUEST_CHECKS) @import("tests").guest.support.cancellation else null;
const constants = @import("mirai").drivers.constants;
const identity = @import("sdk").device.identity.catalog;
const instances = @import("mirai").device.instance.registry;
const interrupts = @import("mirai").interrupts;
const io = @import("asm").io;
const options = @import("options");
const presentation = @import("mirai").device.strings.instance.messages;
const serial = @import("mirai").drivers.serial;
const stream = @import("mirai").device.keyboard.stream;
const strings = @import("mirai").drivers.strings;
const wire = @import("shared").keyboard.constants.wire;

const messages = strings.keyboard.messages;
const ports = constants.keyboard.ports;

var last_scancode: u8 = 0;

pub fn handler(_: u8) void {
    const status = io.port.readByte(ports.STATUS);
    if (status == wire.NOT_PRESENT or status & wire.OUTPUT_FULL == 0 or status & wire.AUXILIARY != 0) return;
    const scancode = io.port.readByte(ports.DATA);
    if (status & wire.OUTPUT_ERROR != 0) return;
    last_scancode = scancode;
    stream.push(scancode);
    if (options.GUEST_CHECKS) cancellation.observe(scancode);
    serial.write.printf(messages.SCANCODE, .{scancode});
}

pub fn register() void {
    interrupts.handlers.hardware.registerHandler(ports.IRQ, &handler);
    stream.attach(instances.register(.Keyboard, ports.IRQ, .{
        .Interface = .Keyboard,
        .Compatible = comptime identity.compatible(strings.keyboard.identity.COMPATIBLE).?,
    }) orelse @panic(presentation.REGISTRY_FULL));
    interrupts.pic.mask.enableIRQ(ports.IRQ);
}

pub fn getLastScancode() u8 {
    return last_scancode;
}

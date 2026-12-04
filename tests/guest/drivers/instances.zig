//! Prove Boot Device Identity And Unpublished Assignment Lifetime

const bounds = @import("shared").device.constants.inventory;
const hardware = @import("mirai").device.instance.registry;
const inputs = @import("tests").guest.constants.drivers.input;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.drivers.input;
const platform = @import("sdk").device.identity.platform;
const ports = @import("mirai").drivers.constants.keyboard.ports;
const verify = @import("tests").guest.support.verify;

pub fn run() !void {
    const keyboard = hardware.find(.Keyboard, ports.IRQ) orelse return error.InvalidFixture;
    const surface = hardware.find(.Framebuffer, 0) orelse return error.InvalidFixture;
    verify.require(keyboard != surface, labels.INSTANCES);

    const first = try kata.create.create();
    errdefer kata.destroy.destroy(first) catch {};
    const second = try kata.create.create();
    defer kata.destroy.destroy(second) catch {};
    const handle = try hardware.reserve(keyboard, first);
    verify.require(hardware.resolve(first, handle) == null, labels.PENDING_ASSIGNMENT);
    if (hardware.reserve(keyboard, second)) |_| {
        verify.require(false, labels.DEVICE_CONTENTION);
    } else |failure| {
        verify.require(failure == error.Busy, labels.DEVICE_CONTENTION);
    }
    const other = try hardware.reserve(surface, second);
    try kata.destroy.destroy(first);
    hardware.retire(second.ID);
    const replacement = try hardware.reserve(keyboard, second);
    verify.require(handle != replacement and other != replacement and hardware.resolve(second, handle) == null, labels.REBOUND_ASSIGNMENT);
    verify.require(try reusable(surface), labels.REUSED_INVENTORY);
}

fn reusable(surface: u64) !bool {
    const owner = try kata.create.create();
    defer kata.destroy.destroy(owner) catch @panic(labels.DISK_CLEANUP);
    const identity = platform.display();
    var previous: u64 = 0;
    var last_handle: u64 = 0;
    for (0..bounds.MAX_INSTANCES + 1) |_| {
        const parent = hardware.branch(.PciFunction, inputs.WATCH_PARENT_LOCATION, identity) orelse return false;
        const child = hardware.child(.Framebuffer, inputs.WATCH_CHILD_LOCATION, identity, parent) orelse return false;
        if (parent <= previous or child <= parent or hardware.forget(child)) return false;
        if (previous != 0) {
            const cursor = (try hardware.next(previous)) orelse return false;
            if (cursor.ID != parent) return false;
        }
        const lease = try hardware.reserve(child, owner);
        if (lease <= last_handle) return false;
        hardware.disable(parent);
        if (hardware.forget(parent) or hardware.forget(child)) return false;
        hardware.retire(owner.ID);
        if (!hardware.forget(child) or !hardware.forget(parent) or try hardware.next(child) != null) return false;
        previous = child;
        last_handle = lease;
    }
    return hardware.find(.Framebuffer, 0) == surface;
}

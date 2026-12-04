//! Register The Configured Detached ATA Devices Once

const ahci = @import("shared").ahci;
const attachment = @import("mirai").device.ahci.attachment;
const guard = @import("asm").interrupts.guard;
const inventory = @import("mirai").device.instance.registry;
const layout = @import("common").constants.memory.layout;
const pci = @import("mirai").device.pci.configuration;
const physmap = @import("mirai").kagami.tables.physmap;
const quarantine = @import("mirai").device.ahci.quarantine;
const registers = @import("mirai").device.ahci.registers;
const storage = @import("mirai").device.ahci.storage;

const Controller = ahci.types.discover.controller.Controller;
const Cursor = ahci.types.discover.configuration.Cursor;
const Location = ahci.types.discover.selection.Location;

var discovered = false;

pub fn scan() !void {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (discovered) return;
    var cursor: Cursor = .{};
    while (true) {
        const item = ahci.discover.pci.next(pci.source(), &cursor) catch |failure| switch (@as(anyerror, failure)) {
            error.InvalidAhciBar, error.InvalidAhciFunction => continue,
            else => return failure,
        };
        const device = item orelse break;
        if (quarantine.contains(device.Address)) continue;
        _ = try storage.controller(device.Address, device.Identity);
        try ports(device);
    }
    discovered = true;
}

fn ports(device: Controller) !void {
    const alias = physmap.uncachedDevicePage(device.Bar) catch |failure| switch (failure) {
        error.InvalidPhysmap => return,
        else => return failure,
    };
    var reclaimable = true;
    defer if (reclaimable) physmap.restoreDevicePage(alias) else quarantine.retain(device.Address);
    const aperture = layout.PHYSMAP_BASE + device.Bar;
    var pending = attachment.readyPorts(aperture) catch return;
    while (pending != 0) {
        const index: u5 = @intCast(@ctz(pending));
        pending &= pending - 1;
        const location: Location = .{ .Address = device.Address, .Port = index };
        if (inventory.find(.Ahci, ahci.discover.location.encode(location)) != null) continue;
        const found = attachment.diskPort(device, aperture, index, &reclaimable) catch |failure| switch (failure) {
            error.AhciPortBusy, error.AhciEngineDidNotStop, error.UnsupportedAhciPort, error.BootDeviceChanged => {
                if (!reclaimable) return;
                continue;
            },
            else => return failure,
        };
        const port = found orelse continue;
        if (registers.detached(port)) _ = try storage.register(location, device.Identity);
    }
}

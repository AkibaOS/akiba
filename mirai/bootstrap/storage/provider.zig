//! Authorize Only The Initial Boot Volume And Its AFS Provider

const attachment = @import("mirai").device.ahci.attachment;
const discovery = @import("shared").ahci.discover.pci;
const guard = @import("asm").interrupts.guard;
const instances = @import("mirai").device.instance.registry;
const kata = @import("mirai").kata;
const pci = @import("mirai").device.pci.configuration;
const postman = @import("mirai").postman;
const transport = @import("mirai").device.ahci.storage;

const Binding = @import("mirai").bootstrap.types.storage.provider.Binding;
const Handoff = @import("mirai").bootstrap.types.storage.handoff.Handoff;
const Kata = kata.types.kata.Kata;
const Thread = @import("mirai").thread.types.thread.Thread;
const Volume = @import("shared").boot.types.volume.Volume;

var binding: ?Binding = null;

pub fn bootReaderAvailable() bool {
    const flags = guard.acquire();
    defer guard.release(flags);
    return binding == null;
}

pub fn attach(supervisor: *const Kata, driver: *const Kata, disk: Handoff) !void {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (binding != null or !kata.lifecycle.isPulse(supervisor)) return error.InvalidState;
    try attachment.verifyDetached(disk.Location);
    const controller = (try discovery.inspect(pci.source(), disk.Location.Address)) orelse return error.InvalidState;
    const instance = try transport.register(disk.Location, controller.Identity);
    _ = try instances.reserve(instance, driver);
    binding = .{ .InstanceID = instance, .PulseID = supervisor.ID, .DriverID = driver.ID, .Volume = disk.Volume };
}

pub fn rollback(driver: *const Kata) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    const active = binding orelse return;
    if (active.DriverID != driver.ID or driver.State != .Born) return;
    instances.retire(driver.ID);
    binding = null;
}

pub fn expected(instance: u64, driver: u64) ?Volume {
    const flags = guard.acquire();
    defer guard.release(flags);
    const active = binding orelse return null;
    if (active.InstanceID != instance or active.DriverID != driver) return null;
    return active.Volume;
}

pub fn confirmDriver(pulse: u64, driver: u64) !u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    const active = if (binding) |*value| value else return error.InvalidState;
    if (active.Confirmed or !usable(active.*, pulse, driver)) return error.InvalidState;
    active.Confirmed = true;
    return active.InstanceID;
}

pub fn readyFor(pulse: u64, driver: u64) bool {
    return readyDriver(pulse) == driver;
}

pub fn readyDriver(pulse: u64) ?u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    const active = binding orelse return null;
    return if (active.Confirmed and usable(active, pulse, active.DriverID)) active.DriverID else null;
}

pub fn bindAfs(pulse: u64, driver: u64, owner: *const Kata) !void {
    const flags = guard.acquire();
    defer guard.release(flags);
    const active = if (binding) |*value| value else return error.InvalidState;
    if (!active.Confirmed or !usable(active.*, pulse, driver) or active.AfsID != null or
        !kata.state.owns(owner) or owner.Permanent or owner.State != .Born) return error.InvalidState;
    active.AfsID = owner.ID;
}

pub fn unbindAfs(owner: *const Kata) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (owner.State != .Born) return;
    if (binding) |*active| if (active.AfsID == owner.ID) {
        active.AfsID = null;
    };
}

pub fn authorizeReader(caller: *Thread, handle: u64, peer: u64) !void {
    const flags = guard.acquire();
    defer guard.release(flags);
    try postman.validate.current(caller);
    const active = binding orelse return error.InvalidCaller;
    if (active.DriverID != caller.Owner.ID or active.AfsID != peer or !active.Confirmed) return error.InvalidCaller;
    const device = instances.resolve(caller.Owner, handle) orelse return error.InvalidCaller;
    if (device.ID != active.InstanceID or !transport.verified(device.ID, handle, active.Volume)) return error.InvalidCaller;
    const client = kata.state.findByID(peer) orelse return error.InvalidCaller;
    if (client.State != .Alive and client.State != .Sleeping) return error.InvalidCaller;
}

fn usable(active: Binding, pulse: u64, driver: u64) bool {
    if (active.PulseID != pulse or active.DriverID != driver) return false;
    const owner = instances.assignedOwner(active.InstanceID) orelse return false;
    if (owner.ID != driver) return false;
    const handle = instances.handleFor(owner) orelse return false;
    return transport.verified(active.InstanceID, handle, active.Volume);
}

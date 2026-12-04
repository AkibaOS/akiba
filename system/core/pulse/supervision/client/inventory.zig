//! Read The Bounded Typed Device Inventory For The Initial Supervisor

const catalog = @import("sdk").device.identity.catalog;
const invoke = @import("shared").invocation.call.native;

const Entry = @import("shared").device.types.inventory.Entry;
const Interface = @import("sdk").device.types.contract.Interface;
const Operation = @import("shared").device.types.inventory.Operation;
const Snapshot = @import("pulse").supervision.types.runtime.inventory.Snapshot;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn capture(output: []Entry) !Snapshot {
    const observed = try revision();
    var previous: u64 = 0;
    var filled: usize = 0;
    while (try next(previous)) |entry| {
        if (filled == output.len) return error.InventoryTooLarge;
        output[filled] = entry;
        filled += 1;
        previous = entry.ID;
    }
    if (observed != try revision()) return error.InventoryChanged;
    return .{ .Revision = observed, .Entries = output[0..filled] };
}

pub fn revision() !u64 {
    return scalar(.Revision, 0);
}

pub fn watch(observed: u64) !void {
    _ = try scalar(.Watch, observed);
}

pub fn unwatch() !void {
    _ = try scalar(.Unwatch, 0);
}

fn scalar(operation: Operation, argument: u64) !u64 {
    const result = invoke.call(.DeviceInventory, @intFromEnum(operation), argument, 0, 0);
    if (result.Status != @intFromEnum(Status.Success)) return error.InventoryRefused;
    return result.Value;
}

pub fn assignedTo(instance: u64, owner: u64, interface: Interface) bool {
    if (instance == 0 or owner == 0) return false;
    const entry = (next(instance - 1) catch return false) orelse return false;
    if (entry.ID != instance or entry.Role != .Endpoint or entry.OwnerID != owner or
        entry.Assignment != .Committed or entry.Availability != .Available) return false;
    const identity = catalog.inspect(&entry.Identity) orelse return false;
    return identity.Interface == interface;
}

fn next(after: u64) !?Entry {
    var entry: Entry = undefined;
    const result = invoke.call(.DeviceInventory, @intFromEnum(Operation.Next), after, @intFromPtr(&entry), @sizeOf(Entry));
    if (result.Status != @intFromEnum(Status.Success)) return error.InventoryRefused;
    if (result.Value == 0) return null;
    if (entry.ID != result.Value or entry.ID <= after) return error.InventoryRefused;
    return entry;
}

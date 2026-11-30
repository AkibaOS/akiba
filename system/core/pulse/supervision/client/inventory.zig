//! Read The Bounded Typed Device Inventory For The Initial Supervisor

const bounds = @import("shared").device.constants.inventory;
const catalog = @import("sdk").device.identity.catalog;
const invoke = @import("shared").invocation.call.native;

const Entry = @import("shared").device.types.inventory.Entry;
const Interface = @import("sdk").device.types.contract.Interface;
const Operation = @import("shared").device.types.inventory.Operation;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn collect(output: *[bounds.MAX_INSTANCES]Entry) ![]const Entry {
    var previous: u64 = 0;
    for (output, 0..) |*entry, index| {
        entry.* = (try next(previous)) orelse return output[0..index];
        previous = entry.ID;
    }
    if (try next(previous) != null) return error.InventoryTooLarge;
    return output;
}

pub fn assignedTo(instance: u64, owner: u64, interface: Interface) bool {
    if (instance == 0 or owner == 0) return false;
    const entry = (next(instance - 1) catch return false) orelse return false;
    if (entry.ID != instance or entry.OwnerID != owner or entry.Assignment != .Committed or entry.Availability != .Available) return false;
    const identity = catalog.decodeIdentity(&entry.Identity) orelse return false;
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

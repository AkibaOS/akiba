//! Read Device Facts Independently Of Bootstrap Driver Admission

const invoke = @import("shared").invocation.call.native;

const Entry = @import("shared").device.types.inventory.Entry;
const Key = @import("shared").device.types.instance.Key;
const Operation = @import("shared").device.types.inventory.Operation;
const Status = @import("shared").persona.types.invocation.Status;

pub fn next(after: u64) !?Entry {
    var entry: Entry = undefined;
    const result = invoke.call(.DeviceInventory, @intFromEnum(Operation.Next), after, @intFromPtr(&entry), 0);
    if (result.Status != @intFromEnum(Status.Success)) return error.InventoryRefused;
    if (result.Value == 0) return null;
    if (entry.ID != result.Value or entry.ID <= after) return error.InventoryRefused;
    return entry;
}

pub fn matchLegacy(key: Key) !u64 {
    const result = invoke.call(.DeviceInventory, @intFromEnum(Operation.MatchLegacy), @intFromEnum(key.Kind), key.Location, 0);
    if (result.Status != @intFromEnum(Status.Success) or result.Value == 0) return error.LaunchFailed;
    return result.Value;
}

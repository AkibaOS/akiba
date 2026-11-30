//! Read The Bounded Typed Device Inventory For The Initial Supervisor

const bounds = @import("shared").device.constants.inventory;
const invoke = @import("shared").invocation.call.native;

const Entry = @import("shared").device.types.inventory.Entry;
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

fn next(after: u64) !?Entry {
    var entry: Entry = undefined;
    const result = invoke.call(.DeviceInventory, @intFromEnum(Operation.Next), after, @intFromPtr(&entry), @sizeOf(Entry));
    if (result.Status != @intFromEnum(Status.Success)) return error.InventoryRefused;
    if (result.Value == 0) return null;
    if (entry.ID != result.Value or entry.ID <= after) return error.InventoryRefused;
    return entry;
}

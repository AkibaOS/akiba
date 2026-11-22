//! Managed Pulse Exchange Context

const Entry = @import("shared").device.types.inventory.Entry;

pub const Context = struct {
    PulseID: u64,
    WeaverID: u64,
    DiskID: u64,
    AfsID: u64,
    KeyboardID: u64,
    DisplayID: u64,
    Startup: bool,
    InitialInventory: []const Entry,
    Outcome: ?(anyerror!bool) = null,
};

//! Consistent Pulse Device Inventory View

const Entry = @import("shared").device.types.inventory.Entry;

pub const Snapshot = struct {
    Revision: u64,
    Entries: []const Entry,

    pub fn last(self: Snapshot) u64 {
        return if (self.Entries.len == 0) 0 else self.Entries[self.Entries.len - 1].ID;
    }

    pub fn available(self: Snapshot, identifier: u64) bool {
        for (self.Entries) |*entry| {
            if (entry.ID == identifier) return entry.Role == .Endpoint and entry.Availability == .Available;
            if (entry.ID > identifier) return false;
        }
        return false;
    }
};

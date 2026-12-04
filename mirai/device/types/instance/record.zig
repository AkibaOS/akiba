//! Kernel Device Instance And Assignment Records

const inventory = @import("shared").device.types.instance;

const Identity = @import("sdk").device.types.contract.Identity;
const Role = @import("shared").device.types.inventory.Role;

pub const Kind = inventory.Kind;

pub const Instance = struct {
    ID: u64,
    Kind: Kind,
    Location: u64,
    Identity: Identity,
    ParentID: u64,
    Role: Role,
};

pub const Assignment = struct {
    Owner: u64,
    Handle: u64,
    Committed: bool = false,
};

pub const Record = struct {
    Device: Instance,
    Assignment: ?Assignment = null,
    Available: bool = true,
};

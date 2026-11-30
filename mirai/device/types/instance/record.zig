//! Kernel Device Instance And Assignment Records

const inventory = @import("shared").device.types.instance;

const EncodedIdentity = @import("sdk").device.types.contract.EncodedIdentity;

pub const Kind = inventory.Kind;

pub const Instance = struct {
    ID: u64,
    Kind: Kind,
    Location: u64,
    Identity: EncodedIdentity,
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

//! Device Inventory Records Without Physical Locators

const EncodedIdentity = @import("sdk").device.types.contract.EncodedIdentity;

pub const Operation = enum(u64) { Next = 0 };
pub const Availability = enum(u64) { Available = 0, Unavailable = 1 };
pub const Assignment = enum(u64) { None = 0, Reserved = 1, Committed = 2 };

pub const Entry = extern struct {
    ID: u64,
    Identity: EncodedIdentity,
    Availability: Availability,
    Assignment: Assignment,
    OwnerID: u64,
};

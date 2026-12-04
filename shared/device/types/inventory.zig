//! Device Inventory Records Without Physical Locators

const Identity = @import("sdk").device.types.contract.Identity;

pub const Operation = enum(u64) { Next = 0, Revision = 1, Watch = 2, Unwatch = 3 };
pub const Role = enum(u64) { Endpoint, Topology };
pub const Availability = enum(u64) { Available = 0, Unavailable = 1 };
pub const Assignment = enum(u64) { None = 0, Reserved = 1, Committed = 2 };

pub const Entry = extern struct {
    ID: u64,
    Identity: Identity,
    Availability: Availability,
    Assignment: Assignment,
    OwnerID: u64,
    ParentID: u64 = 0,
    Role: Role = .Endpoint,
};

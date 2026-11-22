//! Device Inventory Records Without Physical Locators

const Kind = @import("shared").device.types.instance.Kind;

pub const Operation = enum(u64) { Next, MatchLegacy };
pub const Availability = enum(u64) { Available, Unavailable };
pub const Assignment = enum(u64) { None, Reserved, Committed };

pub const Entry = extern struct {
    ID: u64,
    Kind: Kind,
    Availability: Availability,
    Assignment: Assignment,
};

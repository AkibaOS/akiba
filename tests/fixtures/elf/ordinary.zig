//! Ordinary Application Source Without Machine Entry Glue

const witness = @import("tests").fixtures.constants.entry;

pub fn main() void {
    const marker: *volatile u64 = @ptrFromInt(witness.ADDRESS);
    marker.* = witness.WRITTEN;
}

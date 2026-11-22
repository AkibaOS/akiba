//! Match An EFI Loaded Partition To Its Exact Whole Disk

const std = @import("std");

const fixtures = @import("tests").fast.strings.boot.firmware;
const path = @import("shared").boot.device.path;

pub fn verify() !void {
    try std.testing.expect(path.ownsPartition(&fixtures.PRIMARY, &fixtures.ESP));
    try std.testing.expect(path.ownsPartition(&fixtures.PRIMARY, &fixtures.PRIMARY));
    try std.testing.expect(!path.ownsPartition(&fixtures.SECONDARY, &fixtures.ESP));
    try std.testing.expect(!path.ownsPartition(&fixtures.PRIMARY, &fixtures.FILE));
    try std.testing.expect(!path.ownsPartition(&fixtures.PRIMARY, fixtures.ESP[0 .. fixtures.ESP.len - 1]));
}

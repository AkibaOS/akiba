//! Private Launch Startup Record Checks

const std = @import("std");

const sdk = @import("sdk");
const shared = @import("shared");

pub fn preservesRecord() !void {
    const record = sdk.entry.record.wire;
    const launcher = 0x0807060504030201;
    const encoded = record.encode(3, 0x1001, launcher);
    const expected = [32]u8{
        1, 0,  0, 0, 0, 0, 0, 0,
        3, 0,  0, 0, 0, 0, 0, 0,
        1, 16, 0, 0, 0, 0, 0, 0,
        1, 2,  3, 4, 5, 6, 7, 8,
    };
    try std.testing.expectEqualSlices(u8, &expected, &encoded);
    const layout = try record.decode(&expected, 4132);
    try std.testing.expectEqual(@as(u64, 3), layout.IdentityLength);
    try std.testing.expectEqual(@as(u64, 4097), layout.ParameterLength);
    try std.testing.expectEqual(@as(u64, launcher), layout.LauncherID);
    try std.testing.expectEqual(@as(u64, 4132), layout.ByteLength);
}

pub fn rejectsRecord() !void {
    const record = sdk.entry.record.wire;
    var encoded = record.encode(3, 0x1001, 41);
    try std.testing.expectError(error.InvalidRecord, record.decode(encoded[0 .. encoded.len - 1], 8192));
    try std.testing.expectError(error.NoRecordSpace, record.decode(&encoded, 4131));
    encoded[0] = 2;
    try std.testing.expectError(error.InvalidRecord, record.decode(&encoded, 8192));
    encoded = record.encode(0, 0, 41);
    try std.testing.expectError(error.InvalidRecord, record.decode(&encoded, 4096));
    encoded = record.encode(1, std.math.maxInt(u64), 41);
    try std.testing.expectError(error.NoRecordSpace, record.decode(&encoded, std.math.maxInt(u64)));
}

pub fn mapsPages() !void {
    const placement = shared.launch.record.pages;
    try std.testing.expectEqual(@as(u64, 8192), try placement.size(3, 4097, 8192));
    try std.testing.expectEqual(@as(u64, 4096), try placement.size(1, 0, 4096));
    try std.testing.expectError(error.NoRecordSpace, placement.size(3, 4097, 8191));
    try std.testing.expectError(error.NoRecordSpace, placement.size(1, std.math.maxInt(u64), std.math.maxInt(u64)));
    try std.testing.expectError(error.InvalidRecord, placement.size(0, 0, 4096));
}

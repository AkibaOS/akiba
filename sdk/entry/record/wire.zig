//! Encode And Bound Launch Data Independently Of Page Placement

const std = @import("std");

const layout = @import("sdk").entry.constants.record.layout;

const Layout = @import("sdk").entry.types.record.layout.Layout;
const RecordError = @import("sdk").entry.errors.record.wire.RecordError;

pub fn encode(identity: u64, parameters: u64, launcher: u64) [layout.HEADER_BYTES]u8 {
    var bytes: [layout.HEADER_BYTES]u8 = undefined;
    std.mem.writeInt(u64, bytes[0..layout.IDENTITY_LENGTH], layout.VERSION, .little);
    std.mem.writeInt(u64, bytes[layout.IDENTITY_LENGTH..layout.PARAMETER_LENGTH], identity, .little);
    std.mem.writeInt(u64, bytes[layout.PARAMETER_LENGTH..layout.LAUNCHER_ID], parameters, .little);
    std.mem.writeInt(u64, bytes[layout.LAUNCHER_ID..], launcher, .little);
    return bytes;
}

pub fn decode(bytes: []const u8, available: u64) RecordError!Layout {
    if (bytes.len < layout.HEADER_BYTES or std.mem.readInt(u64, bytes[0..layout.IDENTITY_LENGTH], .little) != layout.VERSION)
        return error.InvalidRecord;
    const identity = std.mem.readInt(u64, bytes[layout.IDENTITY_LENGTH..layout.PARAMETER_LENGTH], .little);
    const parameters = std.mem.readInt(u64, bytes[layout.PARAMETER_LENGTH..layout.LAUNCHER_ID], .little);
    return .{
        .IdentityLength = identity,
        .ParameterLength = parameters,
        .LauncherID = std.mem.readInt(u64, bytes[layout.LAUNCHER_ID..layout.HEADER_BYTES], .little),
        .ByteLength = try size(identity, parameters, available),
    };
}

pub fn size(identity: u64, parameters: u64, available: u64) RecordError!u64 {
    if (identity == 0) return error.InvalidRecord;
    const prefix = std.math.add(u64, layout.HEADER_BYTES, identity) catch return error.NoRecordSpace;
    const length = std.math.add(u64, prefix, parameters) catch return error.NoRecordSpace;
    return if (length <= available) length else error.NoRecordSpace;
}

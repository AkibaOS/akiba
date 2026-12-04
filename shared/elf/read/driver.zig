//! Read One Bounded Native Driver Declaration

const std = @import("std");

const elf = @import("shared").elf;
const note = @import("sdk").device.constants.note;
const types = @import("sdk").device.types;

const Offer = types.offer.Offer;

pub fn offer(bytes: []const u8) ?Offer {
    const header = elf.read.header.read(bytes) catch return null;
    if (header.ProgramHeaderCount > note.MAX_PROGRAMS) return null;
    const programs = elf.read.programs.read(bytes, header) catch return null;
    var found: ?Offer = null;
    var remaining = note.MAX_NOTES_BYTES;
    for (programs) |program| {
        if (program.SegmentType != elf.constants.format.SEGMENT_NOTE or program.UnitSize == 0) continue;
        if (program.Offset > bytes.len or program.UnitSize > bytes.len - program.Offset or program.UnitSize > remaining) return null;
        const alignment: usize = switch (program.Alignment) {
            0, 1, note.ALIGNMENT => note.ALIGNMENT,
            @sizeOf(u64) => @sizeOf(u64),
            else => return null,
        };
        const start: usize = @intCast(program.Offset);
        const count: usize = @intCast(program.UnitSize);
        if (start % alignment != 0) return null;
        remaining -= count;
        if (!scan(bytes[start..][0..count], alignment, &found)) return null;
    }
    return found;
}

fn scan(data: []const u8, alignment: usize, found: *?Offer) bool {
    var bytes = data;
    const word = @sizeOf(u32);
    while (bytes.len != 0) {
        if (bytes.len < 3 * word) return false;
        const name_bytes = std.mem.readInt(u32, bytes[0..word], .little);
        const descriptor_bytes = std.mem.readInt(u32, bytes[word..][0..word], .little);
        const kind = std.mem.readInt(u32, bytes[2 * word ..][0..word], .little);
        bytes = bytes[3 * word ..];
        const owner = take(data.len, &bytes, name_bytes, alignment) orelse return false;
        const payload = take(data.len, &bytes, descriptor_bytes, alignment) orelse return false;
        if (kind != note.KIND or !std.mem.eql(u8, owner, note.OWNER)) continue;
        if (found.* != null or payload.len != note.PAYLOAD_BYTES) return false;
        const declaration = types.note.Note.decode(payload[0..note.PAYLOAD_BYTES]);
        if (std.enums.fromInt(types.contract.Interface, declaration.Interface) == null or declaration.Version == 0) return false;
        found.* = declaration;
    }
    return true;
}

fn take(total: usize, bytes: *[]const u8, length: usize, alignment: usize) ?[]const u8 {
    if (length > bytes.*.len) return null;
    const start = total - bytes.*.len;
    const end = (start + length + alignment - 1) & ~(alignment - 1);
    if (end > total) return null;
    const part = bytes.*[0..length];
    bytes.* = bytes.*[end - start ..];
    return part;
}

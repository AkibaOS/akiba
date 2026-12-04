//! Driver Contract Refusals On Actual Linked ELF Bytes

const std = @import("std");

const elf = @import("shared").elf;
const note = @import("sdk").device.constants.note;

const Program = elf.types.format.Elf64ProgramHeader;

pub fn malformed(image: []const u8) !void {
    const allocator = std.testing.allocator;
    const header = try elf.read.header.read(image);
    const programs = try elf.read.programs.read(image, header);
    for (programs, 0..) |program, index| {
        if (program.SegmentType != elf.constants.format.SEGMENT_NOTE) continue;
        const offset: usize = @intCast(program.Offset);
        const size: usize = @intCast(program.UnitSize);
        const original = image[offset..][0..size];
        const changed = try allocator.alloc(u8, image.len + 2 * size);
        defer allocator.free(changed);
        @memcpy(changed[0..image.len], image);
        const wire: *Program = @ptrCast(changed.ptr + @as(usize, @intCast(header.ProgramHeaderOffset)) + index * @sizeOf(Program));
        wire.UnitSize -= 1;
        try std.testing.expect(elf.read.driver.offer(changed[0..image.len]) == null);
        wire.UnitSize = size;
        const version = offset + size - @sizeOf(u64);
        @memset(changed[version..][0..@sizeOf(u64)], 0);
        try std.testing.expect(elf.read.driver.offer(changed[0..image.len]) == null);
        @memcpy(changed[version..][0..@sizeOf(u64)], image[version..][0..@sizeOf(u64)]);
        wire.UnitSize = note.MAX_NOTES_BYTES + 1;
        try std.testing.expect(elf.read.driver.offer(changed) == null);
        wire.Offset = image.len;
        wire.UnitSize = 2 * size;
        @memcpy(changed[image.len..][0..size], original);
        @memcpy(changed[image.len + size ..], original);
        try std.testing.expect(elf.read.driver.offer(changed) == null);
        const word = @sizeOf(u32);
        const header_bytes = 3 * word;
        const vendor = "GNU\x00";
        const note_head = header_bytes + vendor.len;
        const padded_vendor_bytes = note_head + @sizeOf(u64);
        const driver_descriptor_offset = 3 * @sizeOf(u64);
        const padded_driver_bytes = driver_descriptor_offset + note.PAYLOAD_BYTES;
        const notes = changed[image.len..][0 .. padded_vendor_bytes + padded_driver_bytes];
        @memset(notes, 0);
        std.mem.writeInt(u32, notes[0..word], vendor.len, .little);
        std.mem.writeInt(u32, notes[word..][0..word], word, .little);
        @memcpy(notes[header_bytes..][0..vendor.len], vendor);
        const record = notes[padded_vendor_bytes..];
        @memcpy(record[0 .. header_bytes + note.OWNER.len], original[0 .. header_bytes + note.OWNER.len]);
        @memcpy(record[driver_descriptor_offset..], original[size - note.PAYLOAD_BYTES ..]);
        wire.UnitSize = notes.len;
        wire.Alignment = @sizeOf(u64);
        try std.testing.expectEqual(elf.read.driver.offer(image), elf.read.driver.offer(changed));
        return;
    }
    return error.TestUnexpectedResult;
}

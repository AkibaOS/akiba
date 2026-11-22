//! Copy A Diagnostic ELF Without Nonloaded Section Data

const std = @import("std");

const elf = @import("shared").elf;

const Header = elf.types.format.Elf64Header;

pub fn main() !void {
    const allocator = std.heap.page_allocator;
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    if (args.len != 3 or std.mem.eql(u8, args[1], args[2])) return error.InvalidArguments;
    const directory = std.fs.cwd();
    var input = try directory.openFile(args[1], .{});
    defer input.close();
    const size = std.math.cast(usize, try input.getEndPos()) orelse return error.ImageTooLarge;
    const bytes = try input.readToEndAlloc(allocator, size);
    defer allocator.free(bytes);
    const length = try retained(bytes);
    var output = try directory.atomicFile(args[2], .{ .write_buffer = &.{} });
    defer output.deinit();
    try output.file_writer.interface.writeAll(bytes[0..length]);
    try output.finish();
}

fn retained(bytes: []u8) !usize {
    try elf.read.executable.check(bytes);
    const header = try elf.read.header.read(bytes);
    if (!header.isExecutable()) return error.UnsupportedImage;
    const programs = try elf.read.programs.read(bytes, header);
    var end = header.ProgramHeaderOffset + @as(u64, programs.len) * header.ProgramHeaderEntrySize;
    for (programs) |program| {
        if (program.UnitSize == 0) continue;
        if (program.Offset < @sizeOf(Header) or program.Offset > bytes.len or program.UnitSize > bytes.len - program.Offset)
            return error.UnsupportedImage;
        end = @max(end, program.Offset + program.UnitSize);
    }
    const result: *Header = @ptrCast(bytes.ptr);
    result.SectionHeaderOffset = 0;
    result.SectionHeaderEntrySize = 0;
    result.SectionHeaderCount = 0;
    result.SectionIdentityIndex = 0;
    return @intCast(end);
}

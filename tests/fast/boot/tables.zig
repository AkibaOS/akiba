//! Exercise ACPI Keyboard Discovery Against Independent Table Fixtures

const std = @import("std");

const decoder = @import("shared").boot.firmware.acpi;
const fields = @import("tests").fast.constants.boot.tables;
const names = @import("tests").fast.strings.boot.tables;

const Image = [fields.BYTES]u8;

pub fn validRoots() !void {
    for ([_]bool{ false, true }) |extended| {
        var bytes = image(extended, fields.I8042_FLAG);
        try std.testing.expect(find(&bytes));
        bytes = image(extended, 0);
        try std.testing.expect(!find(&bytes));
    }
}

pub fn rejectsMalformed() !void {
    var bytes = image(true, fields.I8042_FLAG);
    bytes[fields.RSDP + fields.EXTENDED_SUM] +%= 1;
    try std.testing.expect(!find(&bytes));
    bytes = image(true, fields.I8042_FLAG);
    bytes[fields.FADT + fields.TABLE_SUM] +%= 1;
    try std.testing.expect(!find(&bytes));
    bytes = image(true, fields.I8042_FLAG);
    const fadt = bytes[fields.FADT..][0..fields.TABLE_HEADER];
    write(u32, fadt, fields.TABLE_LENGTH, fields.TABLE_HEADER);
    seal(fadt, fields.TABLE_SUM);
    try std.testing.expect(!find(&bytes));
    bytes = image(true, fields.I8042_FLAG);
    const root = bytes[fields.ROOT..][0 .. fields.TABLE_HEADER + 2 * @sizeOf(u64)];
    write(u32, root, fields.TABLE_LENGTH, root.len);
    write(u64, root, fields.TABLE_HEADER + @sizeOf(u64), fields.BASE + fields.FADT);
    seal(root, fields.TABLE_SUM);
    try std.testing.expect(!find(&bytes));
    try std.testing.expect(!decoder.advertised(.{ .Context = &bytes, .Read = read }, 0));
}

fn find(bytes: *const Image) bool {
    return decoder.advertised(.{ .Context = bytes, .Read = read }, fields.BASE + fields.RSDP);
}

fn image(extended: bool, flags: u16) Image {
    var bytes: Image = @splat(0);
    const pointer = bytes[fields.RSDP..][0..fields.EXTENDED_BYTES];
    @memcpy(pointer[0..names.RSDP.len], names.RSDP);
    if (extended) {
        pointer[fields.REVISION] = 2;
        write(u32, pointer, fields.RSDP_LENGTH, fields.EXTENDED_BYTES);
        write(u64, pointer, fields.XSDT, fields.BASE + fields.ROOT);
    } else {
        write(u32, pointer, fields.RSDT, @intCast(fields.BASE + fields.ROOT));
    }
    seal(pointer[0..fields.PREFIX_BYTES], fields.LEGACY_SUM);
    if (extended) seal(pointer, fields.EXTENDED_SUM);
    const root_signature = if (extended) names.XSDT else names.RSDT;
    const entry_bytes: usize = if (extended) @sizeOf(u64) else @sizeOf(u32);
    const root = bytes[fields.ROOT..][0 .. fields.TABLE_HEADER + entry_bytes];
    @memcpy(root[0..root_signature.len], root_signature);
    write(u32, root, fields.TABLE_LENGTH, @intCast(root.len));
    if (extended) {
        write(u64, root, fields.TABLE_HEADER, fields.BASE + fields.FADT);
    } else {
        write(u32, root, fields.TABLE_HEADER, @intCast(fields.BASE + fields.FADT));
    }
    seal(root, fields.TABLE_SUM);
    const fadt = bytes[fields.FADT..][0..fields.FADT_BYTES];
    @memcpy(fadt[0..names.FADT.len], names.FADT);
    write(u32, fadt, fields.TABLE_LENGTH, fields.FADT_BYTES);
    fadt[fields.TABLE_REVISION] = 3;
    write(u16, fadt, fields.ARCHITECTURE, flags);
    seal(fadt, fields.TABLE_SUM);
    return bytes;
}

fn seal(bytes: []u8, index: usize) void {
    bytes[index] = 0;
    var sum: u8 = 0;
    for (bytes) |byte| sum +%= byte;
    bytes[index] = 0 -% sum;
}

fn write(comptime T: type, bytes: []u8, offset: usize, value: T) void {
    std.mem.writeInt(T, bytes[offset..][0..@sizeOf(T)], value, .little);
}

fn read(context: *const anyopaque, address: u64, length: usize) ?[]const u8 {
    const bytes: *const Image = @ptrCast(context);
    if (address < fields.BASE or address - fields.BASE >= bytes.len) return null;
    const offset: usize = @intCast(address - fields.BASE);
    if (length > bytes.len - offset) return null;
    return bytes[offset..][0..length];
}

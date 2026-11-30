//! Read The ACPI Claim For An I8042 Controller

const std = @import("std");

const fields = @import("shared").boot.constants.tables;

const Source = @import("shared").boot.types.tables.Source;

pub fn advertised(source: Source, address: u64) bool {
    const prefix = read(source, address, fields.RSDP_BASE_BYTES) orelse return false;
    if (!std.mem.startsWith(u8, prefix, fields.RSDP_SIGNATURE) or !checksum(prefix)) return false;
    const revision = prefix[fields.RSDP_REVISION];
    const rsdt = integer(u32, prefix, fields.RSDP_RSDT);
    if (revision == 0) return scan(u32, source, rsdt, fields.RSDT_SIGNATURE);
    if (revision < fields.ACPI_TWO_REVISION) return false;
    const extended = read(source, address, fields.RSDP_EXTENDED_BYTES) orelse return false;
    const length = integer(u32, extended, fields.RSDP_LENGTH);
    if (length < fields.RSDP_EXTENDED_BYTES) return false;
    const pointer = read(source, address, length) orelse return false;
    if (!checksum(pointer)) return false;
    const xsdt = integer(u64, pointer, fields.RSDP_XSDT);
    return if (xsdt != 0) scan(u64, source, xsdt, fields.XSDT_SIGNATURE) else scan(u32, source, rsdt, fields.RSDT_SIGNATURE);
}

fn scan(comptime Pointer: type, source: Source, address: u64, signature: []const u8) bool {
    const root = table(source, address, signature) orelse return false;
    const entries = root[fields.HEADER_BYTES..];
    if (entries.len % @sizeOf(Pointer) != 0) return false;
    var flags: ?u16 = null;
    var offset: usize = 0;
    while (offset < entries.len) : (offset += @sizeOf(Pointer)) {
        const candidate = integer(Pointer, entries, offset);
        const name = read(source, candidate, fields.FADT_SIGNATURE.len) orelse continue;
        if (!std.mem.eql(u8, name, fields.FADT_SIGNATURE)) continue;
        if (flags != null) return false;
        const fadt = table(source, candidate, fields.FADT_SIGNATURE) orelse return false;
        if (fadt.len < fields.FADT_ARCHITECTURE + @sizeOf(u16) or fadt[fields.HEADER_REVISION] < fields.FADT_ARCHITECTURE_REVISION) return false;
        flags = integer(u16, fadt, fields.FADT_ARCHITECTURE);
    }
    return if (flags) |value| value & fields.I8042 != 0 else false;
}

fn table(source: Source, address: u64, signature: []const u8) ?[]const u8 {
    const header = read(source, address, fields.HEADER_BYTES) orelse return null;
    if (!std.mem.startsWith(u8, header, signature)) return null;
    const length = integer(u32, header, fields.HEADER_LENGTH);
    if (length < fields.HEADER_BYTES) return null;
    const bytes = read(source, address, length) orelse return null;
    return if (checksum(bytes)) bytes else null;
}

fn read(source: Source, address: u64, length: usize) ?[]const u8 {
    if (address == 0) return null;
    const bytes = source.Read(source.Context, address, length) orelse return null;
    return if (bytes.len == length) bytes else null;
}

fn checksum(bytes: []const u8) bool {
    var sum: u8 = 0;
    for (bytes) |byte| sum +%= byte;
    return sum == 0;
}

fn integer(comptime T: type, bytes: []const u8, offset: usize) T {
    return std.mem.readInt(T, bytes[offset..][0..@sizeOf(T)], .little);
}

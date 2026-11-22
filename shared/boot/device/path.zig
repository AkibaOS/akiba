//! Decode A Supported Terminal SATA Node In A Complete Device Path

const std = @import("std");

const fields = @import("shared").boot.constants.device.path;

const Transport = @import("shared").boot.types.transport.Transport;

pub fn decode(bytes: []const u8) Transport {
    var remainder = bytes[0..@min(bytes.len, fields.LIMIT)];
    var seen_node = false;
    var preceding_pci = false;
    var seen_sata = false;
    var terminal_sata = false;
    while (remainder.len >= fields.HEADER_BYTES) {
        const kind = remainder[fields.TYPE_OFFSET];
        const subtype = remainder[fields.SUBTYPE_OFFSET];
        const length = nodeLength(remainder) orelse return .Unknown;
        if (kind == fields.END) {
            if (!seen_node or subtype != fields.END_ENTIRE or length != fields.HEADER_BYTES) return .Unknown;
            return if (terminal_sata) .Sata else .Other;
        }
        const pci = kind == fields.HARDWARE and subtype == fields.PCI;
        const sata = kind == fields.MESSAGING and subtype == fields.SATA;
        if ((pci and length != fields.PCI_BYTES) or (sata and (seen_sata or length != fields.SATA_BYTES))) return .Unknown;
        terminal_sata = sata and preceding_pci;
        preceding_pci = pci;
        seen_sata = seen_sata or sata;
        seen_node = true;
        remainder = remainder[length..];
    }
    return .Unknown;
}

pub fn complete(bytes: []const u8) ?[]const u8 {
    const bounded = bytes[0..@min(bytes.len, fields.LIMIT)];
    var offset: usize = 0;
    while (offset < bounded.len) {
        const node = bounded[offset..];
        const length = nodeLength(node) orelse return null;
        if (node[fields.TYPE_OFFSET] == fields.END) {
            if (offset == 0 or node[fields.SUBTYPE_OFFSET] != fields.END_ENTIRE or length != fields.HEADER_BYTES) return null;
            return bounded[0 .. offset + length];
        }
        offset += length;
    }
    return null;
}

pub fn ownsPartition(whole_bytes: []const u8, loaded_bytes: []const u8) bool {
    const whole = complete(whole_bytes) orelse return false;
    const loaded = complete(loaded_bytes) orelse return false;
    if (std.mem.eql(u8, whole, loaded)) return true;
    const prefix = whole[0 .. whole.len - fields.HEADER_BYTES];
    if (loaded.len != whole.len + fields.HARD_DRIVE_BYTES or !std.mem.startsWith(u8, loaded, prefix)) return false;
    const partition = loaded[prefix.len..];
    return partition[fields.TYPE_OFFSET] == fields.MEDIA and partition[fields.SUBTYPE_OFFSET] == fields.HARD_DRIVE and
        nodeLength(partition) == fields.HARD_DRIVE_BYTES;
}

fn nodeLength(bytes: []const u8) ?usize {
    if (bytes.len < fields.HEADER_BYTES) return null;
    const length = std.mem.readInt(u16, bytes[fields.LENGTH_OFFSET..][0..@sizeOf(u16)], .little);
    return if (length >= fields.HEADER_BYTES and length <= bytes.len) length else null;
}

//! Canonical Bounded Device Property Encoding

const std = @import("std");

const limits = @import("sdk").device.constants.selector;
const names = @import("sdk").device.strings.selector;
const types = @import("sdk").device.types.selector;

const Field = types.Field;
const Selector = types.Selector;
const Tag = types.Tag;
const Value = types.Value;

pub fn encode(fields: []const Field) ?Selector {
    if (fields.len < 2 or fields.len > limits.MAX_FIELDS) return null;
    var sorted: [limits.MAX_FIELDS]Field = undefined;
    @memcpy(sorted[0..fields.len], fields);
    std.mem.sort(Field, sorted[0..fields.len], {}, earlier);
    var result: Selector = .{};
    var used: usize = 0;
    for (sorted[0..fields.len]) |field| {
        if (!token(field.Name)) return null;
        const bytes = switch (field.Value) {
            .Text => |text| text.len,
            .Unsigned => @sizeOf(u64),
            .Flag => @sizeOf(u8),
        };
        if (field.Name.len > limits.MAX_BYTES or bytes > limits.MAX_BYTES) return null;
        const extent = limits.HEADER_BYTES + field.Name.len + bytes;
        if (extent > result.Bytes.len - used) return null;
        const output = result.Bytes[used..][0..extent];
        output[0] = @intCast(field.Name.len);
        output[1] = @intFromEnum(field.Value);
        output[2] = @intCast(bytes);
        @memcpy(output[limits.HEADER_BYTES..][0..field.Name.len], field.Name);
        const value = output[limits.HEADER_BYTES + field.Name.len ..];
        switch (field.Value) {
            .Text => |text| @memcpy(value, text),
            .Unsigned => |number| std.mem.writeInt(u64, value[0..@sizeOf(u64)], number, .little),
            .Flag => |flag| value[0] = @intFromBool(flag),
        }
        used += extent;
    }
    result.Size = @intCast(used);
    return if (valid(&result)) result else null;
}

pub fn valid(selector: *const Selector) bool {
    if (selector.Size == 0 or selector.Size > selector.Bytes.len or
        !std.mem.allEqual(u8, selector.Bytes[selector.Size..], 0)) return false;
    var remaining: []const u8 = selector.Bytes[0..selector.Size];
    var previous: []const u8 = &.{};
    var found = false;
    var count: usize = 0;
    while (remaining.len != 0) {
        const field = take(&remaining) orelse return false;
        if (!token(field.Name) or std.mem.order(u8, previous, field.Name) != .lt) return false;
        if (std.mem.eql(u8, field.Name, names.SOURCE)) {
            if (field.Value != .Text or !token(field.Value.Text)) return false;
            found = true;
        }
        previous = field.Name;
        count += 1;
    }
    return found and count >= 2 and count <= limits.MAX_FIELDS;
}

pub fn same(left: *const Selector, right: *const Selector) bool {
    return left.Size != 0 and left.Size <= left.Bytes.len and left.Size == right.Size and
        std.mem.eql(u8, left.Bytes[0..left.Size], right.Bytes[0..right.Size]);
}

pub fn token(text: []const u8) bool {
    if (text.len == 0 or text[0] < 'a' or text[0] > 'z') return false;
    for (text[1..]) |byte| switch (byte) {
        'a'...'z', '0'...'9', '-' => {},
        else => return false,
    };
    return true;
}

fn take(bytes: *[]const u8) ?Field {
    const input = bytes.*;
    if (input.len < limits.HEADER_BYTES) return null;
    const name_bytes: usize = input[0];
    const tag = std.enums.fromInt(Tag, input[1]) orelse return null;
    const length: usize = input[2];
    const data = input[limits.HEADER_BYTES..];
    if (name_bytes > data.len or length > data.len - name_bytes) return null;
    const payload = data[name_bytes..][0..length];
    const value: Value = switch (tag) {
        .Text => if (payload.len == 0 or std.mem.indexOfScalar(u8, payload, 0) != null or
            !std.unicode.utf8ValidateSlice(payload)) return null else .{ .Text = payload },
        .Unsigned => if (payload.len != @sizeOf(u64)) return null else .{ .Unsigned = std.mem.readInt(u64, payload[0..@sizeOf(u64)], .little) },
        .Flag => if (payload.len != @sizeOf(u8) or payload[0] > 1) return null else .{ .Flag = payload[0] == 1 },
    };
    bytes.* = data[name_bytes + length ..];
    return .{ .Name = data[0..name_bytes], .Value = value };
}

fn earlier(_: void, left: Field, right: Field) bool {
    return std.mem.order(u8, left.Name, right.Name) == .lt;
}

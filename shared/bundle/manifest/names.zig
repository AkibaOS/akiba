//! Interpret The Bundle Type And Compatibility Vocabulary

const std = @import("std");

const schema = @import("shared").bundle.strings.schema;

const BinaryType = @import("shared").bundle.types.manifest.descriptor.BinaryType;
const Interface = @import("shared").bundle.types.manifest.descriptor.Interface;
const Kind = @import("shared").device.types.instance.Kind;

pub fn bundleType(text: []const u8) ?BinaryType {
    return lookup(BinaryType, &schema.CLASSES, text);
}

pub fn interface(text: []const u8) ?Interface {
    return lookup(Interface, &schema.INTERFACES, text);
}

pub fn hardware(text: []const u8) ?Kind {
    return lookup(Kind, &schema.HARDWARE, text);
}

fn lookup(comptime Tag: type, labels: []const []const u8, text: []const u8) ?Tag {
    for (labels, 0..) |label, index| if (std.mem.eql(u8, label, text)) return std.enums.fromInt(Tag, index);
    return null;
}

//! Driver Declaration Shared With The Live Offer

const std = @import("std");

const constants = @import("sdk").device.constants.note;

const Offer = @import("sdk").device.types.offer.Offer;

pub const Note = extern struct {
    NameBytes: u32 = constants.OWNER.len,
    DescriptorBytes: u32 = constants.PAYLOAD_BYTES,
    Kind: u32 = constants.KIND,
    Owner: [constants.OWNER_BYTES]u8,
    Payload: [constants.PAYLOAD_BYTES]u8,

    pub fn init(declaration: Offer) Note {
        var result: Note = .{ .Owner = @splat(0), .Payload = undefined };
        @memcpy(result.Owner[0..constants.OWNER.len], constants.OWNER);
        std.mem.writeInt(u64, result.Payload[0..@sizeOf(u64)], declaration.Interface, .little);
        std.mem.writeInt(u64, result.Payload[@sizeOf(u64)..], declaration.Version, .little);
        return result;
    }

    pub fn offer(self: *const volatile Note) Offer {
        const bytes = self.Payload;
        return decode(&bytes);
    }

    pub fn decode(bytes: *const [constants.PAYLOAD_BYTES]u8) Offer {
        return .{
            .Interface = std.mem.readInt(u64, bytes[0..@sizeOf(u64)], .little),
            .Version = std.mem.readInt(u64, bytes[@sizeOf(u64)..], .little),
        };
    }
};

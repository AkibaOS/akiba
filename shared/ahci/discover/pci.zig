//! Discover Configured AHCI Functions And Their Measured PCI Identities

const identity = @import("sdk").device.identity.pci;
const fields = @import("shared").ahci.constants.discover.pci;
const sizes = @import("common").constants.memory.sizes;
const types = @import("shared").ahci.types.discover;

const Address = types.configuration.Address;
const Controller = types.controller.Controller;
const Cursor = types.configuration.Cursor;
const DiscoverError = @import("shared").ahci.errors.discover.selection.DiscoverError;
const Source = types.configuration.Source;

pub fn inspect(source: Source, address: Address) DiscoverError!?Controller {
    if (address.Function != 0) {
        var primary = address;
        primary.Function = 0;
        if (identifier(source, primary) == null or headerKind(source, primary) & fields.MULTIFUNCTION == 0) return null;
    }
    const id = identifier(source, address) orelse return null;
    return candidate(source, address, headerKind(source, address), id);
}

pub fn next(source: Source, cursor: *Cursor) DiscoverError!?Controller {
    while (cursor.Next < fields.ADDRESS_COUNT) {
        const key: u16 = @intCast(cursor.Next);
        const address: Address = @bitCast(key);
        const id = identifier(source, address) orelse {
            cursor.Next += if (address.Function == 0) fields.FUNCTIONS_PER_SLOT else 1;
            continue;
        };
        const header = headerKind(source, address);
        cursor.Next += if (address.Function == 0 and header & fields.MULTIFUNCTION == 0) fields.FUNCTIONS_PER_SLOT else 1;
        if (try candidate(source, address, header, id)) |device| return device;
    }
    return null;
}

fn identifier(source: Source, address: Address) ?u32 {
    const id = source.Read(source.Context, address, fields.IDENTIFIER_OFFSET);
    const vendor: u16 = @truncate(id);
    return if (vendor != fields.ABSENT_VENDOR and vendor != 0) id else null;
}

fn headerKind(source: Source, address: Address) u8 {
    return @truncate(source.Read(source.Context, address, fields.HEADER_OFFSET) >> fields.HEADER_SHIFT);
}

fn candidate(source: Source, address: Address, header: u8, id: u32) DiscoverError!?Controller {
    const class_word = source.Read(source.Context, address, fields.CLASS_OFFSET);
    const class: u24 = @truncate(class_word >> fields.CLASS_SHIFT);
    if (class != fields.AHCI_CLASS) return null;
    if (header & fields.HEADER_KIND != fields.TYPE_ZERO) return error.InvalidAhciFunction;
    const command: u16 = @truncate(source.Read(source.Context, address, fields.COMMAND_OFFSET));
    const bar = source.Read(source.Context, address, fields.BAR_OFFSET);
    if (command & fields.MEMORY_ENABLE == 0 or bar == 0 or bar & sizes.PAGE_MASK != 0) return error.InvalidAhciBar;
    const subsystem = source.Read(source.Context, address, fields.SUBSYSTEM_OFFSET);
    const subvendor: u16 = @truncate(subsystem);
    return .{
        .Address = address,
        .Bar = bar,
        .Command = command,
        .Identity = identity.device(.Block, .{
            .Model = .{ .Vendor = @truncate(id), .Device = @truncate(id >> @bitSizeOf(u16)) },
            .Class = class,
            .Revision = @truncate(class_word),
            .Subsystem = if (subvendor == 0 or subvendor == fields.ABSENT_VENDOR) null else .{
                .Vendor = subvendor,
                .Device = @truncate(subsystem >> @bitSizeOf(u16)),
            },
        }),
    };
}

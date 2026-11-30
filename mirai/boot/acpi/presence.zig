//! Read ACPI Bytes Only Within Validated Firmware Memory

const keyboard = @import("shared").boot.firmware.acpi;

const BootInfo = @import("mirai").boot.types.sequence.info.BootInfo;

pub fn keyboardController(info: *const BootInfo, address: u64) bool {
    return keyboard.advertised(.{ .Context = info, .Read = read }, address);
}

fn read(context: *const anyopaque, address: u64, length: usize) ?[]const u8 {
    const info: *const BootInfo = @ptrCast(@alignCast(context));
    if (length == 0 or address == 0 or address >= info.PhysmapSize or length > info.PhysmapSize - address) return null;
    const end = address + length;
    var covered = address;
    for (info.MemoryMap) |region| {
        const limit = region.endAddress();
        if (limit <= covered) continue;
        if (region.BaseAddress > covered or (region.RegionType != .ACPIReclaimable and region.RegionType != .ACPINVS)) return null;
        covered = @min(limit, end);
        if (covered == end) {
            const bytes: [*]const u8 = @ptrFromInt(info.PhysmapBase + address);
            return bytes[0..length];
        }
    }
    return null;
}

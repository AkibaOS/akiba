//! Calculate The Exact Physical Pages Covered By A Firmware Surface

const common = @import("common");

const Window = @import("shared").boot.types.framebuffer.Window;

const alignment = common.math.integer;
const sizes = common.constants.memory.sizes;

pub fn pages(base: u64, size: u64, limit: u64) ?Window {
    if (base == 0 or size == 0 or base >= limit or size > limit - base or limit & sizes.PAGE_MASK != 0) return null;
    return .{
        .Start = alignment.alignDown(base, sizes.PAGE_SIZE),
        .End = alignment.alignUp(base + size, sizes.PAGE_SIZE),
    };
}

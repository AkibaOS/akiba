//! Own And Validate Sealed Launch Record Mappings

const common = @import("common");
const config = @import("sdk").entry.constants.record.layout;
const pages = @import("shared").launch.record.pages;
const types = @import("mirai").bootstrap.types.image.preparation;
const user = @import("mirai").user;
const wire = @import("sdk").entry.record.wire;

const ImageError = @import("mirai").bootstrap.errors.image.preparation.ImageError;
const Kata = @import("mirai").kata.types.kata.Kata;
const address = common.constants.memory.layout;
const sizes = common.constants.memory.sizes;

pub fn pageBytes(source: types.Record) ImageError!u64 {
    return pages.size(source.Identity.len, source.Parameters.len, address.USER_SPACE_END + 1 - sizes.PAGE_SIZE);
}

pub fn install(owner: *Kata, span: types.RecordSpan, source: types.Record, launcher: u64) ImageError!void {
    var page = span.Start;
    while (page < span.End) : (page += sizes.PAGE_SIZE) try user.memory.allocate.allocate(owner, page);
    const header = wire.encode(source.Identity.len, source.Parameters.len, launcher);
    const identity = span.Start + header.len;
    try copy(owner, span.Start, &header);
    try copy(owner, identity, source.Identity);
    try copy(owner, identity + source.Identity.len, source.Parameters);
    page = span.Start;
    while (page < span.End) : (page += sizes.PAGE_SIZE) try user.memory.finalize.finalize(owner, page, .ReadOnly);
}

pub fn validate(owner: *const Kata, base: u64, launcher: u64) ImageError!void {
    const limit = address.USER_SPACE_END + 1;
    if (launcher == 0 or base < sizes.PAGE_SIZE or base >= limit or base % sizes.PAGE_SIZE != 0) return error.InvalidRecord;
    var header: [config.HEADER_BYTES]u8 = undefined;
    try user.copy.transfer.read(owner, &header, base);
    const layout = try wire.decode(&header, limit - base);
    if (layout.LauncherID != launcher) return error.InvalidRecord;
    const extent = try pages.size(layout.IdentityLength, layout.ParameterLength, limit - base);
    const end = base + extent;
    var page = base;
    while (page < end) : (page += sizes.PAGE_SIZE) {
        const mapping = user.state.ledger.find(owner, page) orelse return error.InvalidRecord;
        if (mapping.Backing.Stage != .ReadOnly) return error.InvalidRecord;
        try user.state.access.validate(mapping, false);
    }
}

fn copy(owner: *Kata, base: u64, bytes: []const u8) ImageError!void {
    var offset: usize = 0;
    while (offset < bytes.len) {
        const count = @min(bytes.len - offset, user.constants.limits.MAX_COPY_BYTES);
        try user.memory.load.load(owner, base + offset, bytes[offset..][0..count]);
        offset += count;
    }
}

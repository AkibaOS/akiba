//! Round A Checked Launch Record To Owned Page Extents

const sizes = @import("common").constants.memory.sizes;
const wire = @import("sdk").entry.record.wire;

const RecordError = @import("sdk").entry.errors.record.wire.RecordError;

pub fn size(identity: u64, parameters: u64, available: u64) RecordError!u64 {
    const bytes = try wire.size(identity, parameters, available & ~sizes.PAGE_MASK);
    return (bytes + sizes.PAGE_MASK) & ~sizes.PAGE_MASK;
}

//! AFS Catalog Node Validation

const constants = @import("shared").afs.constants;
const node = @import("shared").afs.btree.node;
const search = @import("shared").afs.btree.search;
const types = @import("shared").afs.types;

pub fn catalogNode(buffer: []const u8) bool {
    if (buffer.len < @sizeOf(types.btree.records.NodeDescriptor) or buffer.len > constants.sizes.MAXIMUM_CELL_SIZE) return false;
    const descriptor = @as(*align(1) const types.btree.records.NodeDescriptor, @ptrCast(buffer.ptr)).*;
    if (!descriptor.isLeaf() and !descriptor.isIndex()) return false;
    const offset_bytes = @as(usize, descriptor.RecordCount) * @sizeOf(u16);
    if (offset_bytes > buffer.len - @sizeOf(types.btree.records.NodeDescriptor)) return false;
    const record_limit = buffer.len - offset_bytes;
    var previous: ?*align(1) const types.btree.records.IndexKey = null;
    var record_index: u16 = 0;
    while (record_index < descriptor.RecordCount) : (record_index += 1) {
        const start: usize = node.getRecordOffset(buffer.ptr, @intCast(buffer.len), record_index);
        const end: usize = if (record_index + 1 < descriptor.RecordCount)
            node.getRecordOffset(buffer.ptr, @intCast(buffer.len), record_index + 1)
        else
            record_limit;
        if (start < @sizeOf(types.btree.records.NodeDescriptor) or start >= end or end > record_limit or
            end - start < constants.btree.records.INDEX_KEY_HEADER_SIZE)
        {
            return false;
        }
        const key: *align(1) const types.btree.records.IndexKey = @ptrCast(buffer.ptr + start);
        if (key.KeyLength < constants.btree.records.INDEX_KEY_HEADER_SIZE or key.KeyLength > end - start or
            (key.KeyLength - constants.btree.records.INDEX_KEY_HEADER_SIZE) % @sizeOf(u16) != 0 or
            key.getIdentityLength() > key.Identity.len)
        {
            return false;
        }
        if (previous) |prior| {
            if (search.compareKeys(prior.ParentNodeId, prior.Identity[0..prior.getIdentityLength()], key) >= 0) return false;
        }
        previous = key;
        const payload = buffer[start + key.KeyLength .. end];
        if (descriptor.isIndex()) {
            if (payload.len < @sizeOf(u32)) return false;
            continue;
        }
        if (payload.len < @sizeOf(u16)) return false;
        const record_type: *align(1) const u16 = @ptrCast(payload.ptr);
        switch (record_type.*) {
            constants.records.INDEX_STACK => if (payload.len < @sizeOf(types.catalog.StackRecord)) return false,
            constants.records.INDEX_UNIT => if (payload.len < @sizeOf(types.catalog.UnitRecord)) return false,
            constants.records.INDEX_STACK_THREAD, constants.records.INDEX_UNIT_THREAD => {
                const header_size = @offsetOf(types.catalog.ThreadRecord, "Identity");
                if (payload.len < header_size) return false;
                const thread: *align(1) const types.catalog.ThreadRecord = @ptrCast(payload.ptr);
                if (thread.IdentityLength > thread.Identity.len or
                    @as(usize, thread.IdentityLength) * @sizeOf(u16) > payload.len - header_size)
                {
                    return false;
                }
            },
            else => return false,
        }
    }
    return true;
}

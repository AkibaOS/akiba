//! Mount And Walk A Bounded AFS Catalog

const std = @import("std");

const afs = @import("shared").afs;
const bounds = afs.read.bounds;
const limits = afs.constants.sizes;
const search = afs.btree.search;
const separators = @import("shared").location.constants.separators;

const BlockReader = afs.types.block.BlockReader;
const Catalog = afs.types.reader.Catalog;
const Header = afs.types.btree.records.HeaderRecord;
const Key = afs.types.btree.records.IndexKey;
const Leaf = afs.types.read.leaf.Leaf;
const LocationIterator = @import("shared").location.types.iterator.LocationIterator;
const Node = afs.types.btree.records.NodeDescriptor;
const ReadError = afs.errors.read.transfers.ReadError;
const Stack = afs.types.catalog.StackRecord;
const Unit = afs.types.catalog.UnitRecord;
const Volume = afs.types.volume.VolumeHeader;

pub fn mount(reader: BlockReader, scratch: []u8) ReadError!Catalog {
    try checkReader(reader, scratch);
    reader.readCell(0, scratch) catch return error.ReadFailed;
    const volume = @as(*align(1) const Volume, @ptrCast(scratch.ptr)).*;
    return load(reader, volume, scratch);
}

pub fn mountHeader(reader: BlockReader, volume: Volume, scratch: []u8) ReadError!Catalog {
    try checkReader(reader, scratch);
    return load(reader, volume, scratch);
}

fn checkReader(reader: BlockReader, scratch: []const u8) ReadError!void {
    const size = reader.CellSize;
    if (size < limits.MINIMUM_CELL_SIZE or size > limits.MAXIMUM_CELL_SIZE or !std.math.isPowerOfTwo(size) or
        reader.TotalCells == 0) return error.InvalidVolumeHeader;
    if (scratch.len < size) return error.BufferTooSmall;
}

fn load(reader: BlockReader, volume: Volume, scratch: []u8) ReadError!Catalog {
    const size = reader.CellSize;
    if (!volume.isValid() or volume.CellSize != size or volume.TotalCells > reader.TotalCells or
        volume.FreeCells > volume.TotalCells or volume.IndexSpan.StartCell == 0 or !bounds.spanFits(volume.IndexSpan, volume.TotalCells) or
        volume.CompressionType != afs.constants.flags.COMPRESSION_NONE or volume.EncryptionType != afs.constants.flags.ENCRYPTION_NONE)
        return error.InvalidVolumeHeader;
    var bounded = reader;
    bounded.TotalCells = volume.TotalCells;
    bounded.readCell(volume.IndexSpan.StartCell, scratch) catch return error.ReadFailed;
    const node = @as(*align(1) const Node, @ptrCast(scratch.ptr)).*;
    if (!node.isHeader() or node.RecordCount == 0) return error.InvalidCatalog;
    const index = @as(*align(1) const Header, @ptrCast(scratch.ptr + @sizeOf(Node))).*;
    if (index.NodeSize < @sizeOf(Node) + @sizeOf(Header) or index.NodeSize > size or size % index.NodeSize != 0 or
        index.Depth == 0 or index.Depth > std.math.maxInt(u8) or index.FreeNodes > index.TotalNodes or
        index.RootNode == 0 or index.RootNode >= index.TotalNodes or index.TotalNodes > volume.IndexSpan.CellCount * (size / index.NodeSize) or
        index.FirstLeafNode == 0 or index.FirstLeafNode >= index.TotalNodes or index.LastLeafNode == 0 or index.LastLeafNode >= index.TotalNodes or
        index.Depth != volume.IndexDepth or index.NodeSize != volume.IndexNodeSize or index.RootNode != volume.IndexRootNode or
        index.TotalNodes != volume.IndexTotalNodes) return error.InvalidCatalog;
    return .{ .Reader = bounded, .Index = index, .Volume = volume };
}

pub fn stack(catalog: *const Catalog, parents: []const []const u8, scratch: []u8) ReadError!?u32 {
    var parent_id = afs.constants.nodes.ORIGIN_STACK;
    var wide: [@as(afs.types.btree.records.IndexKey, undefined).Identity.len]u16 = undefined;
    for (parents) |component| {
        const identity = try widen(component, &wide);
        const record = (try exact(Stack, catalog, parent_id, identity, scratch)) orelse return null;
        if (record.NodeId < afs.constants.nodes.FIRST_USER or record.NodeId == parent_id) return error.InvalidCatalog;
        parent_id = record.NodeId;
    }
    return parent_id;
}

pub fn open(catalog: *const Catalog, parents: []const []const u8, name: []const u8, scratch: []u8) ReadError!?Unit {
    const parent_id = (try stack(catalog, parents, scratch)) orelse return null;
    var wide: [@as(afs.types.btree.records.IndexKey, undefined).Identity.len]u16 = undefined;
    const identity = try widen(name, &wide);
    const unit = (try exact(Unit, catalog, parent_id, identity, scratch)) orelse return null;
    if (unit.NodeId < afs.constants.nodes.FIRST_USER) return error.InvalidCatalog;
    return unit;
}

pub fn openLocation(catalog: *const Catalog, path: []const u8, scratch: []u8) ReadError!?Unit {
    var components = LocationIterator.init(path);
    var name = components.next() orelse return null;
    var parent_id = afs.constants.nodes.ORIGIN_STACK;
    var wide: [@as(afs.types.btree.records.IndexKey, undefined).Identity.len]u16 = undefined;
    while (true) {
        const identity = try widen(name, &wide);
        if (components.next()) |next| {
            if (try exact(Stack, catalog, parent_id, identity, scratch)) |parent| {
                if (parent.NodeId < afs.constants.nodes.FIRST_USER or parent.NodeId == parent_id) return error.InvalidCatalog;
                parent_id = parent.NodeId;
                name = next;
                continue;
            }
            if (try exact(Unit, catalog, parent_id, identity, scratch) != null) return error.NotAStack;
            return null;
        }
        const unit = (try exact(Unit, catalog, parent_id, identity, scratch)) orelse return null;
        if (unit.NodeId < afs.constants.nodes.FIRST_USER) return error.InvalidCatalog;
        return unit;
    }
}

pub fn nodeAt(catalog: *const Catalog, index: u32, scratch: []u8) ReadError![]const u8 {
    if (scratch.len < catalog.Reader.CellSize) return error.BufferTooSmall;
    if (index == 0 or index >= catalog.Index.TotalNodes) return error.InvalidCatalog;
    const per_cell = catalog.Reader.CellSize / catalog.Index.NodeSize;
    const cell = catalog.Volume.IndexSpan.StartCell + index / per_cell;
    catalog.Reader.readCell(cell, scratch) catch return error.ReadFailed;
    const offset = (index % per_cell) * catalog.Index.NodeSize;
    const bytes = scratch[offset..][0..catalog.Index.NodeSize];
    if (!afs.btree.validate.catalogNode(bytes)) return error.InvalidCatalog;
    return bytes;
}

fn exact(comptime Record: type, catalog: *const Catalog, parent: u32, identity: []const u16, scratch: []u8) ReadError!?Record {
    const leaf = (try findLeaf(catalog, parent, identity, scratch)) orelse return null;
    const header = descriptor(leaf.Bytes);
    const last = header.RecordCount - 1;
    const lookup = if (Record == Unit) search.searchLeafForUnit else search.searchLeafForStack;
    const located = lookup(leaf.Bytes.ptr, catalog.Index.NodeSize, header.RecordCount, parent, identity) orelse return null;
    const result = located.*;
    const first_equal = search.compareKeys(parent, identity, keyAt(leaf.Bytes, 0)) == 0;
    const last_equal = search.compareKeys(parent, identity, keyAt(leaf.Bytes, last)) == 0;
    if (first_equal) try boundary(catalog, leaf.Number, header.BackwardLink, true, parent, identity, scratch);
    if (last_equal) try boundary(catalog, leaf.Number, header.ForwardLink, false, parent, identity, scratch);
    return result;
}

fn boundary(catalog: *const Catalog, number: u32, neighbor: u32, before: bool, parent: u32, identity: []const u16, scratch: []u8) ReadError!void {
    const edge = if (before) catalog.Index.FirstLeafNode else catalog.Index.LastLeafNode;
    if ((neighbor == 0) != (number == edge) or neighbor == number) return error.InvalidCatalog;
    if (neighbor == 0) return;
    const adjacent = try nodeAt(catalog, neighbor, scratch);
    const header = descriptor(adjacent);
    const link = if (before) header.ForwardLink else header.BackwardLink;
    if (!header.isLeaf() or header.Height != 1 or header.RecordCount == 0 or link != number) return error.InvalidCatalog;
    const key = keyAt(adjacent, if (before) header.RecordCount - 1 else 0);
    const order = search.compareKeys(parent, identity, key);
    if (if (before) order <= 0 else order >= 0) return error.InvalidCatalog;
}

fn keyAt(bytes: []const u8, ordinal: u16) *align(1) const Key {
    return @ptrCast(afs.btree.node.getRecordPointerConst(bytes.ptr, @intCast(bytes.len), ordinal));
}

fn findLeaf(catalog: *const Catalog, parent_id: u32, identity: []const u16, scratch: []u8) ReadError!?Leaf {
    var index = catalog.Index.RootNode;
    var depth = catalog.Index.Depth;
    while (depth != 0) : (depth -= 1) {
        const bytes = try nodeAt(catalog, index, scratch);
        const node = descriptor(bytes);
        if (node.Height != depth or node.RecordCount == 0 or node.isLeaf() != (depth == 1)) return error.InvalidCatalog;
        if (node.isLeaf()) return .{ .Number = index, .Bytes = bytes };
        index = search.searchIndexNode(bytes.ptr, catalog.Index.NodeSize, node.RecordCount, parent_id, identity) orelse return error.InvalidCatalog;
    }
    return error.InvalidCatalog;
}

fn descriptor(bytes: []const u8) Node {
    return @as(*align(1) const Node, @ptrCast(bytes.ptr)).*;
}

fn widen(component: []const u8, output: []u16) ReadError![]const u16 {
    if (component.len == 0 or component.len > output.len) return error.InvalidIdentity;
    for (component, 0..) |character, index| {
        switch (character) {
            0, separators.FORWARD_SLASH, separators.BACK_SLASH => return error.InvalidIdentity,
            else => output[index] = character,
        }
    }
    return output[0..component.len];
}

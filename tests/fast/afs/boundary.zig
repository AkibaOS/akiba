//! Verify Exact Catalog Lookup At Adjacent Leaf Boundaries

const std = @import("std");

const afs = @import("sdk").afs;
const afswrite = @import("shared").afs;
const storage = @import("tests").fast.constants.storage;

const BlockError = afs.errors.block.BlockError;
const Catalog = afs.types.reader.Catalog;
const Descriptor = afs.types.btree.records.NodeDescriptor;
const Tree = @import("tests").fast.types.afs.boundary.Tree;

pub fn duplicate() !void {
    var cells: Tree = @splat(@splat(0));
    describe(&cells[0], .{ .Height = 1, .RecordCount = 1, .ForwardLink = 2 });
    describe(&cells[1], .{ .Height = 1, .RecordCount = 2, .BackwardLink = 1 });
    describe(&cells[2], .{ .Height = 2, .RecordCount = 2, .NodeType = afs.constants.btree.records.NODE_TYPE_INDEX });
    const unit = afswrite.write.stack.createUnitRecord(afs.constants.nodes.FIRST_USER, 0, 0, .{});
    const first = @sizeOf(Descriptor);
    _ = try record(&cells[0], first, 0, 'B', unit);
    const second = try record(&cells[1], first, 0, 'C', unit);
    _ = try record(&cells[1], second, 1, 'D', unit);
    const fence = try record(&cells[2], first, 0, 'B', @as(u32, 1));
    _ = try record(&cells[2], fence, 1, 'D', @as(u32, 2));
    const catalog: Catalog = .{
        .Reader = .{ .Context = &cells, .ReadFn = read, .CellSize = storage.TREE_BYTES, .TotalCells = 5 },
        .Volume = .{ .IndexSpan = .{ .StartCell = 1, .CellCount = 4 }, .IndexNodeSize = storage.TREE_BYTES, .CellSize = storage.TREE_BYTES, .TotalCells = 5 },
        .Index = .{ .RootNode = 3, .Depth = 2, .FirstLeafNode = 1, .LastLeafNode = 2, .NodeSize = storage.TREE_BYTES, .TotalNodes = 4 },
    };
    var scratch: [storage.TREE_BYTES]u8 = undefined;
    try std.testing.expect((try afs.read.catalog.open(&catalog, &.{}, "B", &scratch)) != null);
    _ = try record(&cells[1], first, 0, 'B', unit);
    try std.testing.expectError(error.InvalidCatalog, afs.read.catalog.openLocation(&catalog, "B", &scratch));
}

fn describe(output: []u8, descriptor: Descriptor) void {
    @memcpy(output[0..@sizeOf(Descriptor)], std.mem.asBytes(&descriptor));
}

fn record(output: []u8, start: usize, ordinal: usize, name: u8, payload: anytype) !usize {
    const key = try afswrite.write.stack.createIndexKey(afs.constants.nodes.ORIGIN_STACK, &.{name});
    const value = start + key.KeyLength;
    @memcpy(output[start..value], std.mem.asBytes(&key)[0..key.KeyLength]);
    @memcpy(output[value..][0..@sizeOf(@TypeOf(payload))], std.mem.asBytes(&payload));
    const slot = output.len - (ordinal + 1) * @sizeOf(u16);
    std.mem.writeInt(u16, output[slot..][0..@sizeOf(u16)], @intCast(start), .little);
    return value + @sizeOf(@TypeOf(payload));
}

fn read(context: *anyopaque, cell: u64, output: []u8) BlockError!void {
    const source: *const Tree = @ptrCast(@alignCast(context));
    if (cell < 2 or cell - 2 >= source.len) return error.OutOfBounds;
    @memcpy(output, &source[cell - 2]);
}

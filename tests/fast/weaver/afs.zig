//! Weaver Native Lookup On Writer Produced AFS

const std = @import("std");

const afs = @import("sdk").afs;
const elf = @import("tests").fixtures.constants.elf.layout;
const files = @import("tests").fast.image;
const geometry = @import("tests").fast.constants.image.fixtures;
const letters = @import("sdk").afs.constants.service.postman;
const names = @import("tests").fast.strings.image.witnesses;
const packer = @import("mkafsdisk");
const request = @import("tests").fast.weaver.request;
const strings = @import("tests").fast.weaver.strings.afs;
const weaver = @import("weaver");

const Call = @import("sdk").postman.types.call.Call;
const Client = @import("sdk").afs.types.service.client.Client;
const Device = @import("tests").fast.weaver.types.afs.Device;
const Header = @import("sdk").postman.types.letter.Header;
const Result = @import("sdk").invocation.types.protocol.Result;
const Status = @import("sdk").invocation.types.protocol.Status;

const ALLOCATOR = std.testing.allocator;
const LIBRARY_NAME = @import("tests").fixtures.strings.elf.identities.DYNAMIC_SOURCE;
const OVERSIZED_BYTES: u64 = 128 * 1024 * 1024;
const ENDPOINT: u64 = 17;

var requests: usize = 0;
var reads: usize = 0;

pub fn oversized(program: []const u8) !void {
    requests = 0;
    reads = 0;
    const client: Client = .{ .Endpoint = ENDPOINT, .Timeout = letters.TIMEOUT_TICKS, .Invoke = exchange };
    const source = weaver.library.ipc.source.source(&client);
    const backing = try ALLOCATOR.alloc(u8, program.len + geometry.CELL_BYTES);
    defer ALLOCATOR.free(backing);
    var limit = std.heap.FixedBufferAllocator.init(backing);
    try request.rejectsOversizedLibrary(limit.allocator(), source, program);
    try std.testing.expectEqual(@as(usize, 1), requests);
    try std.testing.expectEqual(@as(usize, 0), reads);
}

fn exchange(call: *const Call, _: u64) Result {
    requests += 1;
    if (call.Type == letters.READ) reads += 1;
    if (call.Destination != ENDPOINT or call.Type != letters.STAT or call.ReplyCapacity != @sizeOf(u64))
        return .{ .Status = @intFromEnum(Status.InvalidArgument), .Value = 0 };
    const size: *[@sizeOf(u64)]u8 = @ptrFromInt(call.Reply);
    std.mem.writeInt(u64, size, OVERSIZED_BYTES, .little);
    const header: *Header = @ptrFromInt(call.Metadata);
    header.* = .{ .Sender = ENDPOINT, .Type = letters.SIZE, .Length = @sizeOf(u64), .ReplyTicket = 0 };
    return .{ .Status = @intFromEnum(Status.Success), .Value = @sizeOf(u64) };
}

pub fn installed(program: []const u8, library: []const u8) !void {
    var temporary = std.testing.tmpDir(.{});
    defer temporary.cleanup();
    try files.fixture.createSource(temporary.dir, true);
    try files.fixture.addModerateUnits(temporary.dir);
    try temporary.dir.makePath(strings.SYSTEM);
    try temporary.dir.makePath(strings.INSTALLED);
    try temporary.dir.writeFile(.{ .sub_path = strings.LIBRARY_PATH, .data = library });
    try temporary.dir.writeFile(.{ .sub_path = strings.SHADOW_PATH, .data = strings.DECOY });
    try temporary.dir.writeFile(.{ .sub_path = strings.INSTALLED_ONLY_PATH, .data = strings.DECOY });
    var paths = try files.fixture.paths(ALLOCATOR, temporary.dir);
    defer paths.deinit();
    const report = try packer.image.create.createDiskImageReported(ALLOCATOR, paths.Source, paths.Output, geometry.IMAGE_MEGABYTES, null);
    const image = try temporary.dir.openFile(names.IMAGE_NAME, .{});
    defer image.close();
    var device: Device = .{ .File = image, .CellSize = report.CellBytes, .Start = report.AfsFirstSector * geometry.SECTOR_BYTES };
    var reader: afs.types.block.BlockReader = .{ .Context = &device, .ReadFn = read, .CellSize = report.CellBytes, .TotalCells = report.TotalCells };
    var cell: [geometry.CELL_BYTES]u8 = undefined;
    reader.TotalCells -= 1;
    try std.testing.expectError(error.InvalidVolumeHeader, afs.read.catalog.mount(reader, &cell));
    reader.TotalCells += 1;
    const volume = try afs.read.catalog.mount(reader, &cell);
    try std.testing.expect(volume.Index.Depth > 1);
    const source = weaver.library.afs.source(&volume);
    var graph = try weaver.library.load.collect.collect(ALLOCATOR, source, program);
    defer graph.deinit();
    try std.testing.expectEqual(@as(usize, 1), graph.Libraries.len);
    const found = graph.get(LIBRARY_NAME) orelse return error.TestUnexpectedResult;
    try std.testing.expectEqualSlices(u8, library, found.Bytes);
    var image_plan = try weaver.image.place.place(ALLOCATOR, &graph, .{
        .Executable = elf.DYNAMIC_EXECUTABLE_BIAS,
        .Libraries = &.{elf.DYNAMIC_LIBRARY_BIAS},
    }, .{ .MinimumAddress = elf.PAGE_BYTES, .MaximumAddress = elf.USER_END, .MaximumPages = elf.MAXIMUM_PAGES }, &.{});
    defer image_plan.deinit();
    var linked = try weaver.link.plan.plan(ALLOCATOR, &image_plan);
    defer linked.deinit();
    try std.testing.expect(linked.Executable.Writes.len != 0);
    try std.testing.expectError(error.LibraryNotFound, weaver.library.load.open.open(ALLOCATOR, source, strings.INSTALLED_ONLY));
    device.Refuse = true;
    try std.testing.expectError(error.LibraryReadFailed, weaver.library.load.open.open(ALLOCATOR, source, LIBRARY_NAME));
}

fn read(context: *anyopaque, cell: u64, destination: []u8) afs.errors.block.BlockError!void {
    const device: *Device = @ptrCast(@alignCast(context));
    if (device.Refuse) return error.ReadFailed;
    const position = device.Start + cell * device.CellSize;
    files.io.readExact(device.File, position, destination) catch return error.ReadFailed;
}

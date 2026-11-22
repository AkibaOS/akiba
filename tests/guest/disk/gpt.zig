//! Compare Exact GPT Bytes Through EFI And Raw Sector Readers

const std = @import("std");

const constants = @import("tests").guest.constants.acquisition;
const fixture = @import("tests").guest.disk.fixture;
const labels = @import("tests").guest.strings.acquisition;
const probe = @import("hikari").disk.table.probe;
const shared = @import("shared").gpt.read.select;
const verify = @import("tests").guest.support.verify;

const AlignedBuffer = @import("hikari").efi.types.buffer.claims.AlignedBuffer;
const ProbeError = @import("hikari").disk.errors.probe.ProbeError;

pub fn run() !void {
    try sharedTable();
    try expandedTable(constants.BLOCK_BYTES, constants.LARGE_ENTRY_COUNT, labels.GPT_COUNT);
    try expandedTable(constants.LARGE_BLOCK_BYTES, constants.ENTRY_COUNT, labels.GPT_BLOCK);
    checksums();
    headerBounds();
    entryBounds();
    readFailures();
    allocationAndMedia();
}

fn sharedTable() !void {
    fixture.reset();
    fixture.encodeGPT();
    const entries = fixture.tableBytes();
    const origin = entries[2 * constants.ENTRY_BYTES ..][0..constants.ENTRY_BYTES];
    const crossing = entries[3 * constants.ENTRY_BYTES ..][0..constants.ENTRY_BYTES];
    @memcpy(crossing, origin);
    @memset(origin, 0);
    sealEntries();
    var scratch: AlignedBuffer = .{};
    const actual = (try probe.read(&fixture.services, &scratch, &fixture.protocol)) orelse return error.InvalidFixture;
    var block: [constants.BLOCK_BYTES]u8 = undefined;
    const expected = (try shared.firstAfs(.{
        .Context = &fixture.device,
        .Read = readRaw,
        .BlockBytes = constants.BLOCK_BYTES,
        .LastLBA = constants.DISK_BLOCKS - 1,
    }, &block)) orelse return error.InvalidFixture;
    const exact = std.meta.eql(actual.Volume, expected) and actual.Volume.FirstLBA == constants.PARTITION_FIRST_LBA and
        actual.Volume.LastLBA == constants.PARTITION_LAST_LBA and actual.Media.isCurrent() and
        std.mem.readInt(u32, actual.Volume.PartitionGUID[0..4], .little) == constants.SELECTED_PARTITION_GUID_LOW and
        fixture.device.Reads[0].LBA == constants.HEADER_LBA and fixture.device.Reads[1].LBA == constants.TABLE_LBA and
        fixture.device.Reads[2].LBA == constants.TABLE_LBA + 1 and fixture.device.Reads[3].LBA == constants.TABLE_LBA and
        fixture.device.Reads[4].LBA == constants.TABLE_LBA + 1 and
        fixture.device.Reads[0].Address % constants.IO_ALIGNMENT == 0 and
        fixture.device.Reads[0].Address == fixture.device.Reads[1].Address and fixture.device.Reads[1].Address == fixture.device.Reads[2].Address and
        fixture.device.Reads[2].Address == fixture.device.Reads[3].Address and fixture.device.Reads[3].Address == fixture.device.Reads[4].Address;
    verify.require(exact and released(1, 1, 5), labels.GPT_SHARED);
    var replacement = fixture.media;
    replacement.MediaId += 1;
    fixture.changeMediaAfterRead(constants.TABLE_LBA + 1, replacement);
    verify.require(rejects(error.MediaChanged, 2, 2, 8), labels.GPT_SHARED_MEDIA);
}

fn readRaw(_: *anyopaque, lba: u64, output: []u8) !void {
    const offset: usize = @intCast(lba * constants.BLOCK_BYTES);
    @memcpy(output, fixture.device.Disk[offset..][0..output.len]);
}

fn expandedTable(block_size: u32, count: u32, comptime label: []const u8) !void {
    fixture.reset();
    fixture.encodeExpandedGPT(block_size, count);
    var scratch: AlignedBuffer = .{};
    const actual = (try probe.read(&fixture.services, &scratch, &fixture.protocol)) orelse return error.InvalidFixture;
    const sectors = (count * constants.ENTRY_BYTES - 1) / block_size + 1;
    verify.require(actual.Volume.BlockBytes == block_size and actual.Volume.FirstLBA == constants.TABLE_LBA + sectors and
        actual.Volume.LastLBA == fixture.media.LastBlock - 1 - sectors and
        fixture.device.Reads[sectors].LBA == constants.TABLE_LBA + sectors - 1 and
        fixture.device.Reads[2 * sectors].LBA == constants.TABLE_LBA + sectors - 1 and released(1, 1, 2 * sectors + 1), label);
}

fn checksums() void {
    fixture.reset();
    fixture.encodeGPT();
    fixture.headerBytes()[56] ^= 1;
    const header = rejects(error.HeaderChecksum, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.tableBytes()[0] ^= 1;
    verify.require(header and rejects(error.TableChecksum, 1, 1, 3), labels.GPT_CRC);
}

fn headerBounds() void {
    fixture.reset();
    fixture.encodeGPT();
    fixture.headerBytes()[0] = 0;
    const signature = rejects(error.InvalidHeader, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU32(fixture.headerBytes(), 8, 0);
    fixture.sealHeader();
    const revision = rejects(error.InvalidHeader, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU32(fixture.headerBytes(), 12, constants.HEADER_BYTES - 1);
    const short = rejects(error.InvalidHeader, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU32(fixture.headerBytes(), 12, constants.BLOCK_BYTES + 1);
    const large = rejects(error.InvalidHeader, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU64(fixture.headerBytes(), 32, fixture.media.LastBlock - 1);
    fixture.sealHeader();
    verify.require(signature and revision and short and large and rejects(error.InvalidHeader, 1, 1, 1), labels.GPT_HEADER);
}

fn entryBounds() void {
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU32(fixture.headerBytes(), 80, 0);
    fixture.sealHeader();
    const empty = rejects(error.InvalidTable, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU32(fixture.headerBytes(), 80, constants.LARGE_ENTRY_COUNT);
    fixture.sealHeader();
    const excessive = rejects(error.InvalidTable, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU32(fixture.headerBytes(), 84, 120);
    fixture.sealHeader();
    const undersized = rejects(error.InvalidTable, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.writeU64(fixture.headerBytes(), 72, constants.FIRST_USABLE_LBA);
    fixture.sealHeader();
    const overlap = rejects(error.InvalidTable, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    const entries = fixture.tableBytes();
    @memcpy(entries[0..constants.ENTRY_BYTES], entries[2 * constants.ENTRY_BYTES ..][0..constants.ENTRY_BYTES]);
    sealEntries();
    const duplicate_type = rejects(error.AmbiguousPartition, 1, 1, 3);
    fixture.reset();
    fixture.encodeGPT();
    const duplicate = fixture.tableBytes();
    @memcpy(duplicate[0..constants.ENTRY_BYTES], duplicate[2 * constants.ENTRY_BYTES ..][0..constants.ENTRY_BYTES]);
    duplicate[0] ^= 1;
    sealEntries();
    verify.require(empty and excessive and undersized and overlap and duplicate_type and rejects(error.AmbiguousPartition, 1, 1, 5), labels.GPT_LAYOUT);
}

fn readFailures() void {
    fixture.reset();
    fixture.encodeGPT();
    fixture.device.FailLBA = constants.HEADER_LBA;
    const header = rejects(error.ReadFailed, 1, 1, 1);
    fixture.reset();
    fixture.encodeGPT();
    fixture.device.FailLBA = constants.TABLE_LBA + 1;
    verify.require(header and rejects(error.ReadFailed, 1, 1, 3), labels.GPT_READ_FAILURE);
}

fn allocationAndMedia() void {
    fixture.reset();
    fixture.encodeGPT();
    fixture.device.FailAllocation = 1;
    verify.require(rejects(error.AllocationFailed, 1, 0, 0), labels.GPT_POOL_FAILURE);
    fixture.reset();
    fixture.encodeGPT();
    var replacement = fixture.media;
    replacement.MediaId += 1;
    fixture.changeMediaAfterRead(constants.HEADER_LBA, replacement);
    verify.require(rejects(error.MediaChanged, 1, 1, 1), labels.GPT_MEDIA);
}

fn sealEntries() void {
    fixture.writeU32(fixture.headerBytes(), 88, std.hash.Crc32.hash(fixture.tableBytes()[0..constants.TABLE_BYTES]));
    fixture.sealHeader();
}

fn rejects(expected: ProbeError, allocations: usize, frees: usize, reads: usize) bool {
    var scratch: AlignedBuffer = .{};
    const refused = if (probe.read(&fixture.services, &scratch, &fixture.protocol)) |_| false else |failure| failure == expected;
    return scratch.Pool.isEmpty() and refused and released(allocations, frees, reads);
}

fn released(allocations: usize, frees: usize, reads: usize) bool {
    return fixture.device.AllocateCalls == allocations and fixture.device.FreeCalls == frees and fixture.device.ReadCalls == reads and fixture.clean();
}

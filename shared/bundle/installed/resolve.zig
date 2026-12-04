//! Resolve And Validate Exact Installed Bundle Members

const std = @import("std");

const driver = @import("shared").bundle.manifest.driver;
const executable = @import("shared").elf.read.executable;
const limits = @import("shared").bundle.constants.contract;
const location = @import("shared").location.installed.resolve;
const manifest = @import("shared").bundle.manifest.read;
const paths = @import("shared").location.constants.installed.identity;

const Descriptor = @import("shared").bundle.types.manifest.descriptor.Descriptor;
const Reader = @import("shared").bundle.types.installed.reader.Reader;
const ResolveError = @import("shared").bundle.errors.installed.resolve.ResolveError;
const Scope = @import("shared").location.types.installed.location.Scope;
const Snapshot = @import("shared").bundle.types.installed.snapshot.Snapshot;

pub fn open(reader: Reader, allocator: std.mem.Allocator, scope: Scope, identity: []const u8, maximum: usize) ResolveError!Snapshot {
    var description = try describe(reader, allocator, scope, identity);
    const bytes = try binary(reader, allocator, scope, identity, maximum);
    errdefer allocator.free(bytes);
    if (description.Type == .Driver) description.Provider = driver.declaration(description, bytes) orelse return error.InvalidDriverNote;
    return .{ .Description = description, .Bytes = bytes };
}

pub fn describe(reader: Reader, allocator: std.mem.Allocator, scope: Scope, identity: []const u8) ResolveError!Descriptor {
    var buffer: [paths.MAX_PATH_BYTES]u8 = undefined;
    const path = location.memberPath(&buffer, scope, identity, .Manifest) catch return error.InvalidIdentity;
    const bytes = (try reader.Read(reader.Context, allocator, path, limits.MAX_MANIFEST_BYTES)) orelse return error.MissingManifest;
    defer allocator.free(bytes);
    const description = try manifest.parse(allocator, bytes);
    if (location.scopeKind(scope) != location.bundleKind(description.Type)) return error.TypeMismatch;
    if (description.Type == .Gui) return error.UnsupportedType;
    return description;
}

fn binary(reader: Reader, allocator: std.mem.Allocator, scope: Scope, identity: []const u8, maximum: usize) ResolveError![]u8 {
    var buffer: [paths.MAX_PATH_BYTES]u8 = undefined;
    const path = location.memberPath(&buffer, scope, identity, .Binary) catch return error.InvalidIdentity;
    const bytes = (try reader.Read(reader.Context, allocator, path, maximum)) orelse return error.MissingBinary;
    errdefer allocator.free(bytes);
    executable.check(bytes) catch return error.InvalidExecutable;
    return bytes;
}

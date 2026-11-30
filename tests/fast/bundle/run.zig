//! Installed Bundle And Manifest Regression Entry

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const elf = @import("shared").elf.read.executable;
const fields = @import("tests").fast.constants.bundle.elf;
const fixtures = @import("tests").fixtures.strings.bundle;
const image = @import("tests").fast.bundle.image;
const manifest = @import("shared").bundle.manifest.read;
const shapes = @import("tests").fast.strings.bundle.shape;

const Identity = @import("sdk").device.types.contract.Identity;
const Interface = @import("sdk").device.types.contract.Interface;
const Recipe = @import("shared").bundle.types.manifest.recipe.Recipe;

test "first party declarations emit manifests the installed reader accepts with their exact role" {
    const allocator = std.testing.allocator;
    const ahci = try manifest.parse(allocator, @embedFile("ahcimanifest"));
    const afs = try manifest.parse(allocator, @embedFile("afsmanifest"));
    const keyboard = try manifest.parse(allocator, @embedFile("keyboardmanifest"));
    const display = try manifest.parse(allocator, @embedFile("displaymanifest"));
    try std.testing.expect(afs.Type == .Service);
    try std.testing.expectEqual(.Compatible, manifest.rank(ahci, device(.Block, fixtures.AHCI_COMPATIBLE), 1).?);
    try std.testing.expectEqual(.Compatible, manifest.rank(keyboard, device(.Keyboard, fixtures.PS2_COMPATIBLE), 1).?);
    try std.testing.expectEqual(.Compatible, manifest.rank(display, device(.Display, fixtures.DISPLAY_COMPATIBLE), 1).?);
}

test "the native recipe keeps layout independent of type and rejects unsupported GUI" {
    const cli: Recipe = .{ .Target = .{ .Binary = .Cli } };
    const driver: Recipe = .{ .Target = .{ .Binary = .Driver } };
    const fixed: Recipe = .{ .Target = .{ .Binary = .Driver }, .Profile = .Fixed };
    const gui: Recipe = .{ .Target = .{ .Binary = .Gui } };
    const invalid_init: Recipe = .{ .Target = .Init };
    try cli.validate();
    try driver.validate();
    try fixed.validate();
    try std.testing.expectEqual(.Dynamic, driver.Profile);
    try std.testing.expectError(error.UnsupportedType, gui.validate());
    try std.testing.expectError(error.IncompatibleProfile, invalid_init.validate());
}

test "one World manifest describes all supported bundle types without granting hardware" {
    const allocator = std.testing.allocator;
    const binary = try manifest.parse(allocator, fixtures.DESCRIPTOR);
    try std.testing.expect(binary.Type == .Cli);
    const keyboard = device(.Keyboard, fixtures.PS2_COMPATIBLE);
    try std.testing.expect(manifest.rank(binary, keyboard, 1) == null);
    const driver = try manifest.parse(allocator, fixtures.DRIVER);
    try std.testing.expect(driver.Type == .Driver);
    try std.testing.expectEqual(.Compatible, manifest.rank(driver, keyboard, 1).?);
    try std.testing.expect(manifest.rank(driver, keyboard, 2) == null);
    try std.testing.expect(manifest.rank(driver, device(.Display, fixtures.DISPLAY_COMPATIBLE), 1) == null);
    try std.testing.expect((try manifest.parse(allocator, fixtures.GUI)).Type == .Gui);
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.MISSING_TYPE));
    try std.testing.expectError(error.UnsupportedType, manifest.parse(allocator, fixtures.UNKNOWN_TYPE));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.LEGACY_SCHEMA_FIELD));
    try std.testing.expectError(error.UnsupportedABI, manifest.parse(allocator, fixtures.UNSUPPORTED_ABI));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.ESCAPE));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.DUPLICATE_MATCH));
    try std.testing.checkAllAllocationFailures(allocator, parseDriver, .{});
}

test "services cannot claim device matches and drivers must declare their contract" {
    const allocator = std.testing.allocator;
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.SERVICE_CLAIMS_DRIVER));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.DRIVER_WITHOUT_CLAIMS));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.INVALID_ID));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.INVALID_HARDWARE_ID));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.LEGACY_MATCH));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.UNKNOWN_PROTOCOL));
    const wrong = try manifest.parse(allocator, fixtures.WRONG_PAIR);
    try std.testing.expect(manifest.rank(wrong, device(.Display, fixtures.DISPLAY_COMPATIBLE), 1) == null);
    const additional = try manifest.parse(allocator, fixtures.UNKNOWN_ID);
    try std.testing.expect(manifest.rank(additional, device(.Keyboard, fixtures.PS2_COMPATIBLE), 1) == null);
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.NO_MATCH));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.ZERO_PROTOCOL));
}

test "a driver bundle accepts a canonical exact PCI hardware identity" {
    const driver = try manifest.parse(std.testing.allocator, fixtures.EXACT_PCI_DRIVER);
    try std.testing.expectEqual(.Driver, driver.Type);
    try std.testing.expectEqual(@as(?u64, 1), driver.Provides.get(.Block));
}

test "typed bundles resolve exact nested members in a writer-produced AFS image" {
    try image.verify(@embedFile("dynamicimage"));
}

test "oversized manifests are refused before the parser allocates" {
    try std.testing.expectError(error.TooLarge, manifest.parse(std.testing.failing_allocator, &shapes.OVERSIZED_BYTES));
}

test "plain ELF requires the native machine and a file backed executable entry" {
    const program = @embedFile("dynamicimage");
    try elf.check(program);
    const allocator = std.testing.allocator;
    const changed = try allocator.dupe(u8, program);
    defer allocator.free(changed);
    std.mem.writeInt(u16, changed[fields.MACHINE_OFFSET..][0..@sizeOf(u16)], fields.AARCH64_MACHINE, .little);
    try std.testing.expectError(error.UnsupportedArchitecture, elf.check(changed));
    @memcpy(changed, program);
    std.mem.writeInt(u64, changed[fields.ENTRY_OFFSET..][0..@sizeOf(u64)], fields.OUTSIDE_IMAGE, .little);
    try std.testing.expectError(error.InvalidEntryPoint, elf.check(changed));
}

fn device(interface: Interface, name: []const u8) Identity {
    return .{ .Interface = interface, .Compatible = catalog.compatible(name).? };
}

fn parseDriver(allocator: std.mem.Allocator) !void {
    try std.testing.expect((try manifest.parse(allocator, fixtures.DRIVER)).Type == .Driver);
}

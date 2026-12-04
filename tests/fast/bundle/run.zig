//! Installed Bundle And Manifest Regression Entry

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const declarations = @import("shared").elf.read.driver;
const elf = @import("shared").elf.read.executable;
const lease = @import("sdk").device.lease;
const fields = @import("tests").fast.constants.bundle.elf;
const fixtures = @import("tests").fixtures.strings.bundle;
const image = @import("tests").fast.bundle.image;
const driver_contract = @import("shared").bundle.manifest.driver;
const manifest = @import("shared").bundle.manifest.read;
const notes = @import("tests").fast.bundle.notes;
const shapes = @import("tests").fast.strings.bundle.shape;

const Identity = @import("sdk").device.types.contract.Identity;
const Recipe = @import("shared").bundle.types.manifest.recipe.Recipe;
const KEYBOARD: Identity = .{ .Interface = .Keyboard, .Platform = .{ .I8042Keyboard = 1 } };
const DISPLAY: Identity = .{ .Interface = .Display, .Platform = .UefiGopLinear };

test "first party declarations emit manifests the installed reader accepts with their exact role" {
    const allocator = std.testing.allocator;
    const ahci = try manifest.parse(allocator, @embedFile("ahcimanifest"));
    const afs = try manifest.parse(allocator, @embedFile("afsmanifest"));
    const keyboard = try manifest.parse(allocator, @embedFile("keyboardmanifest"));
    const display = try manifest.parse(allocator, @embedFile("displaymanifest"));
    try std.testing.expect(afs.Type == .Service);
    const block: Identity = .{ .Interface = .Block, .Compatible = catalog.compatible(fixtures.AHCI_COMPATIBLE).? };
    try std.testing.expectEqual(.Compatible, manifest.rank(ahci, block).?);
    try std.testing.expectEqual(.Compatible, manifest.rank(keyboard, KEYBOARD).?);
    try std.testing.expectEqual(.Compatible, manifest.rank(display, DISPLAY).?);
    try std.testing.expect(keyboard.Provider == null and display.Provider == null and ahci.Provider == null);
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
    try std.testing.expect(manifest.rank(binary, KEYBOARD) == null);
    const driver = try manifest.parse(allocator, fixtures.DRIVER);
    try std.testing.expect(driver.Type == .Driver);
    try std.testing.expectEqual(.Compatible, manifest.rank(driver, KEYBOARD).?);
    try std.testing.expect(manifest.rank(driver, .{ .Interface = .Keyboard, .Platform = .{ .I8042Keyboard = 2 } }) == null);
    try std.testing.expect(manifest.rank(driver, DISPLAY) == null);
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
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.LEGACY_PROVIDES));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.INVALID_PORT));
    try std.testing.expectError(error.InvalidManifest, manifest.parse(allocator, fixtures.INVALID_SURFACE));
    const additional = try manifest.parse(allocator, fixtures.UNKNOWN_ID);
    try std.testing.expect(manifest.rank(additional, KEYBOARD) == null);
}

test "a driver bundle accepts a canonical exact PCI hardware identity" {
    const driver = try manifest.parse(std.testing.allocator, fixtures.EXACT_PCI_DRIVER);
    try std.testing.expectEqual(.Driver, driver.Type);
    try std.testing.expectEqual(@as(usize, 1), driver.HardwareCount);
    try std.testing.expect(driver.Provider == null);
}

test "typed bundles resolve exact nested members in a writer-produced AFS image" {
    try image.verify(@embedFile("dynamicimage"), @embedFile("keyboardimage"));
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

test "real fixed and position independent driver images carry one checked declaration" {
    const cases = .{
        .{ @embedFile("ahciimage"), lease.offer(.Block) },
        .{ @embedFile("keyboardimage"), lease.offer(.Keyboard) },
        .{ @embedFile("displayimage"), lease.offer(.Display) },
    };
    inline for (cases) |case| try std.testing.expectEqual(case[1], declarations.offer(case[0]).?);
    try std.testing.expect(declarations.offer(@embedFile("dynamicimage")) == null);
}

test "a typed platform rule rejects a driver ELF that offers a different interface" {
    const descriptor = try manifest.parse(std.testing.allocator, fixtures.DRIVER);
    try std.testing.expectEqual(lease.offer(.Keyboard), driver_contract.declaration(descriptor, @embedFile("keyboardimage")).?);
    try std.testing.expect(driver_contract.declaration(descriptor, @embedFile("displayimage")) == null);
}

test "driver declarations are bounded and unique, and respect ELF note alignment" {
    try notes.malformed(@embedFile("displayimage"));
}

fn parseDriver(allocator: std.mem.Allocator) !void {
    try std.testing.expect((try manifest.parse(allocator, fixtures.DRIVER)).Type == .Driver);
}

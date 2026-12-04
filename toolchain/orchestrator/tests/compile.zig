//! Explicit Manual Check Targets

const std = @import("std");

const boot = @import("boot.zig");
const bundles = @import("../../../tests/fixtures/strings/bundle.zig");
const catalog = @import("../executable/catalog.zig");
const diagnostics = @import("../bootloader/bootloader.zig");
const diskfixture = @import("../../../tests/fixtures/strings/elf/boot.zig");
const executable = @import("../executable/compile.zig");
const firmware = @import("firmware.zig");
const fixture = @import("fixture.zig");
const installed = @import("../../../tests/fixtures/strings/weaver.zig");
const kernel = @import("../kernel/kernel.zig");
const menu = @import("menu.zig");
const names = @import("../strings/names.zig");
const packing = @import("../strings/packing.zig");
const paths = @import("../strings/paths.zig");
const policy_fixture = @import("../../../tests/fixtures/strings/policy.zig");
const progress = @import("pack.zig");
const services = @import("../../../tests/fixtures/strings/service.zig");
const staging = @import("../stage/stage.zig");
const steps = @import("../strings/steps/descriptions.zig");
const storage = @import("storage.zig");
const suites = @import("../strings/suites.zig");
const types = @import("../types/types.zig");

const Collection = @import("../types/executable/artifacts.zig").Collection;
const Output = @import("../types/executable/artifacts.zig").Output;

pub fn add(builder: *std.Build, modules: types.modules.dependencies.Modules, bootloader: *std.Build.Step.Compile, packer: *std.Build.Step.Compile, stager: *std.Build.Step.Compile, validator: *std.Build.Step.Compile, outputs: []const Output, binaries: *const Collection) void {
    const checks = builder.createModule(.{ .root_source_file = builder.path(paths.TESTS_ROOT) });
    checks.addImport(names.MODULE_TESTS, checks);
    checks.addImport(names.MODULE_COMMON, modules.Common);
    checks.addImport(names.MODULE_SHARED, modules.Shared);
    checks.addImport(names.MODULE_SDK, modules.Sdk);
    const weaver = builder.createModule(.{ .root_source_file = builder.path(paths.WEAVER_ROOT) });
    weaver.addImport(names.MODULE_WEAVER, weaver);
    weaver.addImport(names.MODULE_COMMON, modules.Common);
    weaver.addImport(names.MODULE_SHARED, modules.Shared);
    weaver.addImport(names.MODULE_SDK, modules.Sdk);
    checks.addImport(names.MODULE_WEAVER, weaver);
    const supervisor = builder.createModule(.{ .root_source_file = builder.path(paths.PULSE_ROOT) });
    supervisor.addImport(names.EXECUTABLE_PULSE, supervisor);
    supervisor.addImport(names.MODULE_SHARED, modules.Shared);
    supervisor.addImport(names.MODULE_COMMON, modules.Common);
    supervisor.addImport(names.MODULE_SDK, modules.Sdk);
    checks.addImport(names.EXECUTABLE_PULSE, supervisor);
    const tool = builder.createModule(.{ .root_source_file = builder.path(paths.MKAFSDISK_ROOT) });
    tool.addImport(names.EXECUTABLE_MKAFSDISK, tool);
    tool.addImport(names.MODULE_COMMON, modules.Common);
    tool.addImport(names.MODULE_SHARED, modules.Shared);
    tool.addImport(names.MODULE_SDK, modules.Sdk);
    checks.addImport(names.EXECUTABLE_MKAFSDISK, tool);
    const keyboard = executable.project(builder, modules.Sdk, paths.KEYBOARD_DECODER);
    const display = executable.project(builder, modules.Sdk, paths.DISPLAY_PIXELS);
    const dynamic = fixture.dynamic(builder);
    const step = builder.step(names.STEP_FAST_CHECKS, steps.FAST_CHECKS_DESCRIPTION);
    for (suites.FAST) |suite| {
        const root = builder.createModule(.{
            .root_source_file = builder.path(suite.Root),
            .target = builder.graph.host,
            .optimize = .Debug,
        });
        root.addImport(names.MODULE_TESTS, checks);
        root.addImport(names.MODULE_COMMON, modules.Common);
        root.addImport(names.MODULE_SHARED, modules.Shared);
        root.addImport(names.MODULE_SDK, modules.Sdk);
        root.addImport(names.MODULE_WEAVER, weaver);
        root.addImport(names.EXECUTABLE_PULSE, supervisor);
        if (std.mem.eql(u8, suite.Name, names.EXECUTABLE_DISPLAY)) {
            root.addImport(names.EXECUTABLE_DISPLAY, display);
            root.addAnonymousImport(names.IMPORT_DISPLAY_IMAGE, .{ .root_source_file = binaries.file(.Display) });
        }
        if (std.mem.eql(u8, suite.Name, names.EXECUTABLE_KEYBOARD)) {
            root.addImport(names.EXECUTABLE_KEYBOARD, keyboard);
            root.addAnonymousImport(names.IMPORT_KEYBOARD_IMAGE, .{ .root_source_file = binaries.file(.Keyboard) });
        }
        if (std.mem.eql(u8, suite.Root, paths.WEAVER_TEST_ROOT)) {
            root.addAnonymousImport(names.IMPORT_AHCI_IMAGE, .{ .root_source_file = binaries.file(.Ahci) });
            root.addAnonymousImport(names.IMPORT_ORDINARY_IMAGE, .{ .root_source_file = fixture.ordinary(builder, modules).getEmittedBin() });
            root.addAnonymousImport(names.IMPORT_DYNAMIC_IMAGE, .{ .root_source_file = dynamic.Program });
            root.addAnonymousImport(names.IMPORT_DYNAMIC_LIBRARY, .{ .root_source_file = dynamic.Library });
        }
        if (std.mem.eql(u8, suite.Root, paths.BUNDLE_TEST_ROOT)) {
            root.addAnonymousImport(names.IMPORT_DYNAMIC_IMAGE, .{ .root_source_file = dynamic.Program });
            root.addAnonymousImport(names.IMPORT_AHCI_IMAGE, .{ .root_source_file = binaries.file(.Ahci) });
            root.addAnonymousImport(names.IMPORT_KEYBOARD_IMAGE, .{ .root_source_file = binaries.file(.Keyboard) });
            root.addAnonymousImport(names.IMPORT_DISPLAY_IMAGE, .{ .root_source_file = binaries.file(.Display) });
            root.addAnonymousImport(names.IMPORT_AHCI_MANIFEST, .{ .root_source_file = binaries.manifest(.Ahci).? });
            root.addAnonymousImport(names.IMPORT_AFS_MANIFEST, .{ .root_source_file = binaries.manifest(.Afs).? });
            root.addAnonymousImport(names.IMPORT_KEYBOARD_MANIFEST, .{ .root_source_file = binaries.manifest(.Keyboard).? });
            root.addAnonymousImport(names.IMPORT_DISPLAY_MANIFEST, .{ .root_source_file = binaries.manifest(.Display).? });
        }
        const executable_name = builder.fmt(suites.EXECUTABLE, .{suite.Name});
        const tests = builder.addTest(.{ .name = executable_name, .root_module = root, .use_llvm = true });
        const run = builder.addRunArtifact(tests);
        run.has_side_effects = true;
        step.dependOn(&run.step);
    }
    const guest = kernel.compile.addGuest(builder, modules, dynamic);
    const selector = boot.artifact(builder, modules, .{
        .Diagnostic = diagnostics.compile.artifact(builder, modules, true),
        .Firmware = firmware.artifact(builder, modules),
        .Menu = menu.artifact(builder, modules),
        .Ordinary = bootloader,
    });
    const fixtures = builder.addWriteFiles();
    var entries: std.ArrayList(Output) = .empty;
    const addFile = staging.assemble.add;
    addFile(builder, &entries, services.WORLD_PATH, fixtures.add(services.WORLD_PATH, services.WORLD));
    for (outputs) |output| {
        const file = if (std.mem.eql(u8, output.Path, paths.HIKARI_OUTPUT)) selector.getEmittedBin() else output.File;
        addFile(builder, &entries, output.Path, file);
    }
    addFile(builder, &entries, paths.GUEST_OUTPUT, progress.compact(builder, modules.Shared, guest.getEmittedBin()));
    addFile(builder, &entries, diskfixture.PATH, dynamic.Program);
    addFile(builder, &entries, installed.ORDINARY_BINARY, fixture.linked(builder, modules, installed.ORDINARY_IDENTITY, dynamic.Library));
    addFile(builder, &entries, installed.ORDINARY_MANIFEST, fixtures.add(installed.ORDINARY_MANIFEST, installed.MANIFEST));
    addFile(builder, &entries, installed.INSTALLED_BINARY, dynamic.Program);
    addFile(builder, &entries, installed.INSTALLED_MANIFEST, fixtures.add(installed.INSTALLED_MANIFEST, installed.MANIFEST));
    addFile(builder, &entries, installed.GUI_BINARY, dynamic.Program);
    addFile(builder, &entries, installed.GUI_MANIFEST, fixtures.add(installed.GUI_MANIFEST, installed.GUI_DESCRIPTION));
    addFile(builder, &entries, services.INSTALLED_BINARY, dynamic.Program);
    addFile(builder, &entries, services.INSTALLED_MANIFEST, fixtures.add(services.INSTALLED_MANIFEST, services.MANIFEST));
    addFile(builder, &entries, installed.MISFILED_BINARY, dynamic.Program);
    addFile(builder, &entries, installed.MISFILED_MANIFEST, fixtures.add(installed.MISFILED_MANIFEST, services.MANIFEST));
    addFile(builder, &entries, bundles.CHECK_BINARY, dynamic.Program);
    addFile(builder, &entries, bundles.CHECK_MANIFEST, fixtures.add(bundles.CHECK_MANIFEST, bundles.DESCRIPTOR));
    addFile(builder, &entries, policy_fixture.MANIFEST_PATH, fixtures.add(policy_fixture.MANIFEST_PATH, policy_fixture.MANIFEST));
    addFile(builder, &entries, policy_fixture.BINARY_PATH, binaries.file(.Ahci));
    addFile(builder, &entries, installed.INSTALLED_LIBRARY, dynamic.Library);
    storage.add(builder, fixtures, &entries);
    const stage = staging.assemble.create(builder, stager, entries.items, services.WORLD_PATH, false);
    const image = staging.pack.image(builder, stage, packer, paths.GUEST_IMAGE_NAME, packing.GUEST_IMAGE_MB, catalog.checks(builder, validator, stage));
    const runner_options = builder.addOptions();
    runner_options.addOptionPath(names.OPTION_GUEST_IMAGE, image);
    const runner_checks = builder.createModule(.{ .root_source_file = builder.path(paths.TESTS_ROOT) });
    runner_checks.addImport(names.MODULE_TESTS, runner_checks);
    runner_checks.addOptions(names.MODULE_RUNNER_OPTIONS, runner_options);
    const host_os = builder.graph.host.result.os.tag;
    const host = builder.createModule(.{
        .root_source_file = builder.path(paths.RUNNER_ROOT),
        .target = builder.graph.host,
        .optimize = .ReleaseSafe,
        .link_libc = host_os != .windows and host_os != .linux,
    });
    host.addImport(names.MODULE_TESTS, runner_checks);
    const runner = builder.addExecutable(.{ .name = names.EXECUTABLE_RUNNER, .root_module = host });
    const install = builder.addInstallArtifact(runner, .{});
    const runner_step = builder.step(names.STEP_GUEST_RUNNER, steps.GUEST_RUNNER_DESCRIPTION);
    runner_step.dependOn(&install.step);
    const guests = builder.addRunArtifact(runner);
    guests.stdio = .inherit;
    if (builder.args) |arguments| guests.addArgs(arguments);
    builder.step(names.STEP_GUEST, steps.GUEST_DESCRIPTION).dependOn(&guests.step);
}

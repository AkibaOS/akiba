//! Start And Supervise The First System Services

const asset = @import("shared").pulse.strings.bootstrap;
const bootstrap = @import("pulse").supervision.bootstrap;
const runtime = @import("pulse").supervision.runtime.run;
const service = @import("pulse").supervision.client.service;
const storage = @import("pulse").supervision.storage;

const AFS = @embedFile(asset.AFS_IMPORT);
export const afs_bootstrap: [AFS.len]u8 linksection(asset.AFS_SECTION) = AFS[0..AFS.len].*;
const AHCI = @embedFile(asset.AHCI_IMPORT);
export const ahci_bootstrap: [AHCI.len]u8 linksection(asset.AHCI_SECTION) = AHCI[0..AHCI.len].*;

pub fn main() noreturn {
    boot() catch |failure| runtime.failed(switch (failure) {
        error.AfsServiceRejected => .AfsBundle,
        error.BootstrapCleanupFailed => .Cleanup,
        else => .Services,
    });
}

fn boot() !noreturn {
    const weaver = try bootstrap.start();
    const ahci = storage.ahci.start() catch |failure| return service.rollback(failure, &.{weaver});
    const afs = storage.afs.start(ahci.KataID, &afs_bootstrap) catch |failure| return service.rollback(failure, &.{ ahci.KataID, weaver });
    bootstrap.configure(weaver, afs) catch |failure| return service.rollback(failure, &.{ afs, ahci.KataID, weaver });
    runtime.start(weaver, afs, ahci) catch |failure| return service.rollback(failure, &.{ afs, ahci.KataID, weaver });
}

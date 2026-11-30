//! Start And Supervise The First System Services

const asset = @import("shared").pulse.strings.bootstrap;
const bootstrap = @import("pulse").supervision.bootstrap;
const runtime = @import("pulse").supervision.runtime.run;
const storage = @import("pulse").supervision.storage;

const AFS = @embedFile(asset.AFS_IMPORT);
export const afs_bootstrap: [AFS.len]u8 linksection(asset.AFS_SECTION) = AFS[0..AFS.len].*;
const AHCI = @embedFile(asset.AHCI_IMPORT);
export const ahci_bootstrap: [AHCI.len]u8 linksection(asset.AHCI_SECTION) = AHCI[0..AHCI.len].*;
const WEAVER = @embedFile(asset.WEAVER_IMPORT);
export const weaver_bootstrap: [WEAVER.len]u8 linksection(asset.WEAVER_SECTION) = WEAVER[0..WEAVER.len].*;

pub fn main() noreturn {
    boot() catch |failure| runtime.failed(if (failure == error.AfsServiceRejected) .AfsBundle else .Services);
}

fn boot() !noreturn {
    const weaver = try bootstrap.start();
    const ahci = try storage.ahci.start();
    const afs = try storage.afs.start(ahci.KataID, &afs_bootstrap);
    try bootstrap.configure(weaver, afs);
    runtime.start(weaver, afs, ahci);
}

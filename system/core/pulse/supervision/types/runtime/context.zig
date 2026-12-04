//! System Supervisor Runtime Ownership

const Bank = @import("pulse").supervision.types.runtime.planning.Bank;
const BootDisk = @import("pulse").supervision.types.runtime.boot.BootDisk;
const Configuration = @import("pulse").supervision.types.runtime.planning.Configuration;
const Entry = @import("shared").device.types.inventory.Entry;
const Model = @import("pulse").supervision.types.plan.state.Model;
const Phase = @import("shared").pulse.types.supervision.report.Phase;

pub const Context = struct {
    Plan: *Model,
    WeaverID: u64,
    Disk: BootDisk,
    AfsID: u64,
    Phase: Phase = .Starting,
    Inventory: []Entry,
    Revision: u64,
    LastDevice: u64,
    Configuration: *const Configuration,
    Banks: [2]Bank,
    ActiveBank: usize = 0,
    Watching: bool = true,
    FailedShutdown: bool = false,
};

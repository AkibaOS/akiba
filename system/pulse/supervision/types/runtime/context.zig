//! System Supervisor Runtime Ownership

const BootDisk = @import("pulse").supervision.types.runtime.boot.BootDisk;
const Model = @import("pulse").supervision.types.plan.state.Model;
const Phase = @import("shared").pulse.types.supervision.report.Phase;

pub const Context = struct {
    Plan: *Model,
    WeaverID: u64,
    Disk: BootDisk,
    AfsID: u64,
    Phase: Phase = .Starting,
};

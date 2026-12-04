//! Resident Configuration And Reusable Plan Buffers

const Catalog = @import("shared").bundle.types.installed.catalog.Catalog;
const Job = @import("pulse").world.types.parse.document.Job;
const Service = @import("pulse").supervision.types.plan.state.Service;
const World = @import("pulse").world.types.parse.supervision.World;

pub const Configuration = struct {
    World: World,
    Drivers: Catalog,
    Services: Catalog,

    pub fn deinit(self: *Configuration) void {
        self.Services.deinit();
        self.Drivers.deinit();
        self.World.deinit();
    }
};

pub const Bank = struct {
    Jobs: []Job,
    Services: []Service,
    Order: []usize,
};

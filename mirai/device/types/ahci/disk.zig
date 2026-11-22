//! Per Instance AHCI Transfer And Geometry State

const Location = @import("shared").ahci.types.discover.selection.Location;
const Volume = @import("shared").boot.types.volume.Volume;

pub const Disk = struct {
    ID: u64,
    Location: Location,
    Handle: u64 = 0,
    Volume: ?Volume = null,
    LastSector: ?u64 = null,
};

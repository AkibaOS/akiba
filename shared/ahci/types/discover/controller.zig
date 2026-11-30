//! Checked Firmware Configured AHCI Aperture

const Address = @import("shared").ahci.types.discover.configuration.Address;
const Identity = @import("sdk").device.types.contract.Identity;

pub const Controller = struct {
    Address: Address,
    Bar: u32,
    Command: u16,
    Identity: Identity,
};

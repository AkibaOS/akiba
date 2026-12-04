//! Measured PCI Device And Board Matching Facts

pub const Model = struct {
    Vendor: u16,
    Device: u16,
};

pub const Profile = struct {
    Model: Model,
    Class: u24,
    Subsystem: ?Model = null,
    Revision: ?u8 = null,
};

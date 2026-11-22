//! Author Inputs And The Host Compiler Adapter

pub const Source = struct {
    Path: []const u8,
    Sdk: []const u8,
    Backend: ?[]const u8,
};

pub const Input = union(enum) { Source: Source, Linked: []const u8 };

pub const Request = struct {
    Input: Input,
    Manifest: []const u8,
    Identity: []const u8,
    Destination: []const u8,
};

//! Checked AFS Volume Tied To A Firmware Media Snapshot

const MediaSnapshot = @import("hikari").disk.types.media.MediaSnapshot;
const Volume = @import("shared").boot.types.volume.Volume;

pub const Located = struct {
    Media: MediaSnapshot,
    Volume: Volume,
};

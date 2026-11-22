//! Bounded Read Only AFS Catalog View

const afs = @import("shared").afs;

const BlockReader = afs.types.block.BlockReader;
const HeaderRecord = afs.types.btree.records.HeaderRecord;
const VolumeHeader = afs.types.volume.VolumeHeader;

pub const Catalog = struct {
    Reader: BlockReader,
    Index: HeaderRecord,
    Volume: VolumeHeader,
};

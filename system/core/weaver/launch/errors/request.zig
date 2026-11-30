//! Weaver Provisioning And Layout Errors

const RecordError = @import("sdk").entry.errors.record.wire.RecordError;
const weaver = @import("weaver");

pub const RequestError = weaver.image.errors.layout.LayoutError || weaver.library.errors.library.LibraryError ||
    weaver.link.errors.link.LinkError || RecordError || error{
    CacheBusy,
    InvalidChild,
    InvalidTemplateHandle,
    InvalidStack,
    InvalidTicket,
    ProvisionRefused,
    RollbackRefused,
};

//! Ordinary Pulse Activation Refusals

pub const PulseBootError = error{
    AfsServiceNotReady,
    AfsServiceRejected,
    AhciDriverNotReady,
    BootVolumeMissing,
    BootstrapCleanupFailed,
    PulseDidNotEnterPersona,
    ServiceStartupFailed,
    WeaverNotReady,
};

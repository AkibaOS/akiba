//! Ordinary Pulse Activation Refusals

pub const PulseBootError = error{
    AfsServiceNotReady,
    AhciDriverNotReady,
    BootVolumeMissing,
    PulseDidNotEnterPersona,
    ServiceStartupFailed,
    WeaverNotReady,
};

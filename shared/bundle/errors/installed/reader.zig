//! Bounded Bundle Source Read Errors

const ClientError = @import("shared").afs.errors.service.client.ClientError;

pub const ReadError = ClientError || error{MissingStack};

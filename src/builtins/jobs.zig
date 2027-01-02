const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub var next_jobs_id: u8 = 1;

pub fn run(allocator: std.mem.Allocator, io: std.Io, ctx: *Context, args: []const []const u8) !RunResult {
    _ = allocator;
    _ = io;
    _ = ctx;
    _ = args;
    return .@"continue";
}

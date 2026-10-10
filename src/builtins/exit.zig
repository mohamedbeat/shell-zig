const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;
const std = @import("std");

pub fn run(_: std.mem.Allocator, _: std.Io, _: *Context, _: []const []const u8) !RunResult {
    return .exit;
}

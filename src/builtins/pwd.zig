const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(_: std.mem.Allocator, io: std.Io, ctx: *Context, args: []const []const u8) !RunResult {
    _ = args;
    var buf: [std.fs.max_path_bytes]u8 = undefined;
    const n = try std.process.currentPath(io, &buf);
    try ctx.stdout.interface.print("{s}\n", .{buf[0..n]});
    return .@"continue";
}

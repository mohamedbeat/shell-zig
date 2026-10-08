const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(ctx: *Context, args: []const []const u8) !RunResult {
    var out = std.Io.Writer.Allocating.init(ctx.allocator);
    defer out.deinit();

    for (args, 0..) |arg, i| {
        if (i > 0) try out.writer.writeByte(' ');
        try out.writer.writeAll(arg);
    }
    try out.writer.writeByte('\n');
    try ctx.stdout.interface.writeAll(out.written());
    return .@"continue";
}


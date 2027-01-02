const std = @import("std");
const registry = @import("registry.zig");
const parser = @import("parser.zig");
const executor = @import("executor.zig");
const completion = @import("completion.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena;
    const allocator = arena.allocator();
    var stdout = std.Io.File.stdout().writer(init.io, &.{});
    const envs = init.environ_map;

    var ctx = registry.Context{ .envs = envs, .stdout = &stdout };
    completion.init(allocator, io, envs);
    completion.rl_attempted_completion_function = completion.completer;

    while (true) {
        const linePtr = completion.readline("$ ") orelse break;
        defer std.c.free(linePtr);
        const line = std.mem.span(linePtr);

        const parsed = try parser.parseLine(allocator, line);
        const cmd = switch (parsed) {
            .empty => continue,
            .failure => |f| {
                try stdout.interface.print(
                    "Failed to run {s}: {s}\n",
                    .{ f.name, @errorName(f.err) },
                );
                continue;
            },
            .command => |c| c,
        };

        const outcome = try executor.execute(allocator, io, &ctx, cmd);
        if (outcome == .exit) break;
        _ = arena.reset(.retain_capacity);
    }
}

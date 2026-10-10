const std = @import("std");
const registry = @import("registry.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena;
    const allocator = arena.allocator();
    var stdout = std.Io.File.stdout().writer(init.io, &.{});
    var stdin_buf: [4096]u8 = undefined;
    var stdin = std.Io.File.stdin().readerStreaming(init.io, &stdin_buf);
    const envs = init.environ_map;

    var cwd: [std.fs.max_path_bytes]u8 = undefined;
    const n = try std.process.currentPath(io, &cwd);

    var ctx = registry.Context{ .envs = envs, .stdout = &stdout, .cwd = "" };
    ctx.cwd = cwd[0..n];

    while (true) {
        try stdout.interface.print("$ ", .{});

        const line = (try stdin.interface.takeDelimiter('\n')) orelse break;

        var it = std.mem.tokenizeScalar(u8, line, ' ');
        const name = it.next() orelse continue;
        const rest = it.rest();
        const args = try tokenize(allocator, rest);

        const result: registry.RunResult = if (registry.lookup(name)) |builtin|
            try builtin.run(allocator, io, &ctx, args)
        else blk: {
            // find binary
            _ = registry.resolveBinary(io, allocator, envs, name) orelse {
                try stdout.interface.print("{s}: command not found\n", .{name});
                break :blk .@"continue";
            };

            var argv: std.ArrayList([]const u8) = .empty;
            try argv.append(allocator, name);
            try argv.appendSlice(allocator, args);

            var child = std.process.spawn(io, .{ .argv = argv.items }) catch |e| {
                try stdout.interface.print("Failed to run {s}: {s}\n", .{ name, @errorName(e) });
                break :blk .@"continue";
            };
            _ = try child.wait(io);
            break :blk .@"continue";
        };

        if (result == .exit) break;
    }
}

fn tokenize(allocator: std.mem.Allocator, rest: []const u8) ![][]const u8 {
    var args_buff: std.ArrayList([]const u8) = .empty;

    var arg_buff: std.ArrayList(u8) = .empty;

    var in_squotes = false;
    for (rest) |c| {
        if (c == '\'') {
            in_squotes = !in_squotes;
            continue;
        }

        if (!in_squotes and c == ' ') {
            if (arg_buff.items.len > 0) {
                try args_buff.append(allocator, arg_buff.items);
                arg_buff = .empty;
            }
            continue;
        }
        try arg_buff.append(allocator, c);
    }

    if (arg_buff.items.len > 0) {
        try args_buff.append(allocator, arg_buff.items);
    }

    return args_buff.items;
}

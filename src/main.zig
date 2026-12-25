const std = @import("std");
const registry = @import("registry.zig");
const redirect = @import("redirect.zig");
const compeletion = @import("completion.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena;
    const allocator = arena.allocator();
    var stdout = std.Io.File.stdout().writer(init.io, &.{});
    // var stdin_buf: [4096]u8 = undefined;
    // var stdin = std.Io.File.stdin().readerStreaming(init.io, &stdin_buf);
    const envs = init.environ_map;

    var ctx = registry.Context{ .envs = envs, .stdout = &stdout };
    compeletion.init(allocator, io, envs);

    compeletion.rl_attempted_completion_function = compeletion.completer;

    // shell loop
    while (true) {
        // try stdout.interface.print("$ ", .{});

        const linePtr = compeletion.readline("$ ") orelse break;
        defer std.c.free(linePtr);
        const line = std.mem.span(linePtr);

        var it = std.mem.tokenizeScalar(u8, line, ' ');
        const name = it.next() orelse continue;
        const rest = it.rest();
        const args = try tokenize(allocator, rest);

        const parsedCommand = redirect.parseRedirects(allocator, args) catch |e| {
            try stdout.interface.print("Failed to run {s}: {s}\n", .{ name, @errorName(e) });
            continue;
        };

        const result: registry.RunResult = if (registry.lookup(name)) |builtin|
            try builtin.run(allocator, io, &ctx, parsedCommand.args)
        else blk: {
            // find binary
            _ = registry.resolveBinary(io, allocator, envs, name) orelse {
                try stdout.interface.print("{s}: command not found\n", .{name});
                break :blk .@"continue";
            };

            var argv: std.ArrayList([]const u8) = .empty;
            try argv.append(allocator, name);
            try argv.appendSlice(allocator, parsedCommand.args);

            var opts: std.process.SpawnOptions = .{ .argv = argv.items };
            var out_file: ?std.Io.File = null;
            var err_file: ?std.Io.File = null;
            defer {
                if (out_file) |f| {
                    f.close(io);
                }
                if (err_file) |f| {
                    f.close(io);
                }
            }

            if (parsedCommand.out) |r| {
                out_file = redirect.open(io, r) catch |e| {
                    try stdout.interface.print("Failed to open file {s}: {s}\n", .{ r.path, @errorName(e) });
                    break :blk .@"continue";
                };
                opts.stdout = .{ .file = out_file.? };
            }
            if (parsedCommand.err) |r| {
                err_file = redirect.open(io, r) catch |e| {
                    try stdout.interface.print("Failed to open file {s}: {s}\n", .{ r.path, @errorName(e) });
                    break :blk .@"continue";
                };
                opts.stderr = .{ .file = err_file.? };
            }

            var child = std.process.spawn(io, opts) catch |e| {
                try stdout.interface.print("Failed to run {s}: {s}\n", .{ name, @errorName(e) });
                break :blk .@"continue";
            };
            _ = try child.wait(io);

            break :blk .@"continue";
        };

        // free after finishing command buitin or binary
        if (result == .exit) break;
        _ = arena.reset(.retain_capacity);
    }
}

fn tokenize(allocator: std.mem.Allocator, rest: []const u8) ![][]const u8 {
    var args_buff: std.ArrayList([]const u8) = .empty;

    var arg_buff: std.ArrayList(u8) = .empty;

    var in_squotes = false;
    var in_dquotes = false;
    var arg_dirty = false;

    for (rest) |c| {
        if (in_squotes) {
            if (c == '\'') {
                in_squotes = false;
            } else {
                try arg_buff.append(allocator, c);
            }
        } else if (in_dquotes) {
            if (c == '"') {
                in_dquotes = false;
            } else {
                // whitespace and other special chars are literal inside double quotes
                try arg_buff.append(allocator, c);
            }
        } else {
            switch (c) {
                '"' => {
                    in_dquotes = true;
                    arg_dirty = true;
                },
                '\'' => {
                    in_squotes = true;
                    arg_dirty = true;
                },
                ' ', '\t' => {
                    if (arg_dirty or arg_buff.items.len > 0) {
                        try args_buff.append(allocator, arg_buff.items);
                        arg_buff = .empty;
                        arg_dirty = false;
                    }
                },
                else => try arg_buff.append(allocator, c),
            }
        }
    }

    if (arg_dirty or arg_buff.items.len > 0) {
        try args_buff.append(allocator, arg_buff.items);
    }

    return args_buff.items;
}

const std = @import("std");
const pwd = @import("builtins/pwd.zig");
const typ_command = @import("type.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena;
    const allocator = arena.allocator();
    var stdout = std.Io.File.stdout().writer(init.io, &.{});
    var stdin_buf: [4096]u8 = undefined;
    var stdin = std.Io.File.stdin().readerStreaming(init.io, &stdin_buf);
    const envs = init.environ_map;

    while (true) {
        try stdout.interface.print("$ ", .{});

        const command = try stdin.interface.takeDelimiter('\n');

        if (std.mem.eql(u8, command.?, "exit")) {
            break;
        }
        if (std.mem.eql(u8, command.?, "pwd")) {
            const p = try pwd.pwd(io);
            try stdout.interface.print("{s}\n", .{p});
            continue;
        }

        if (std.mem.startsWith(u8, command.?, "echo ")) {
            try stdout.interface.print("{s}\n", .{command.?[5..]});
        } else if (std.mem.startsWith(u8, command.?, "type ")) {
            const arg = command.?[5..];
            try typ_command.type_command(arg, io, allocator, envs, &stdout);
        } else {
            // find binary
            var cmd_it = std.mem.tokenizeScalar(u8, command.?, ' ');
            const binary = cmd_it.next();
            if (binary == null) {
                continue;
            }

            _ = typ_command.resolveBinary(io, allocator, envs, binary.?) orelse {
                try stdout.interface.print("{s}: command not found\n", .{binary.?});
                continue;
            };

            var argv: std.ArrayList([]const u8) = .empty;
            try argv.append(allocator, binary.?);
            while (cmd_it.next()) |item| {
                try argv.append(allocator, item);
            }

            var child = std.process.spawn(io, .{ .argv = argv.items }) catch |e| {
                try stdout.interface.print("Failed to run {s}: {s}\n", .{ binary.?, @errorName(e) });
                continue;
            };
            _ = try child.wait(io);
        }
    }
}

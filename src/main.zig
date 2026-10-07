const std = @import("std");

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

        if (std.mem.startsWith(u8, command.?, "echo ")) {
            try stdout.interface.print("{s}\n", .{command.?[5..]});
        } else if (std.mem.startsWith(u8, command.?, "type ")) {
            const arg = command.?[5..];

            // find builtins
            const found_builtin = find_builtin(arg);
            if (found_builtin) {
                try stdout.interface.print("{s} is a shell builtin\n", .{arg});
                continue;
            }

            // TODO: find executables later
            const path = envs.get("PATH") orelse {
                try stdout.interface.print("PATH is not set\n", .{});
                continue;
            };
            var found_path: ?[]const u8 = null;
            var paths = std.mem.splitScalar(u8, path, ':');
            while (paths.next()) |p| {
                const exec_path = std.fmt.allocPrint(allocator, "{s}/{s}", .{ p, arg }) catch {
                    try stdout.interface.print("Cannot allocate memory for string formating\n", .{});
                    continue;
                };
                const file = std.Io.Dir.openFileAbsolute(io, exec_path, .{}) catch null;

                if (file) |f| {
                    defer f.close(io);

                    const stats = file.?.stat(io) catch {
                        continue;
                    };

                    if (stats.permissions.toMode() & 0o111 != 0) {
                        found_path = p;
                        break;
                    }
                }
            }

            if (found_path != null) {
                try stdout.interface.print("{s} is {s}/{s}\n", .{ arg, found_path.?, arg });
            } else {
                try stdout.interface.print("{s}: not found\n", .{arg});
            }
        } else {
            try stdout.interface.print("{s}: command not found\n", .{command.?});
        }
    }
}

pub fn find_builtin(command: []const u8) bool {
    const builtins = &[_][]const u8{ "type", "echo", "exit" };
    for (builtins) |item| {
        if (std.mem.eql(u8, item, command)) {
            return true;
        }
    }
    return false;
}

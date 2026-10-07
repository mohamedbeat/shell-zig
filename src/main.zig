const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var stdout = std.Io.File.stdout().writer(init.io, &.{});
    var stdin_buf: [4096]u8 = undefined;
    var stdin = std.Io.File.stdin().readerStreaming(init.io, &stdin_buf);

    while (true) {
        try stdout.interface.print("$ ", .{});

        const command = try stdin.interface.takeDelimiter('\n');

        if (std.mem.eql(u8, command.?, "exit")) {
            break;
        }

        if (std.mem.startsWith(u8, command.?, "echo ")) {
            try stdout.interface.print("{s}\n", .{command.?[5..]});
        } else if (std.mem.startsWith(u8, command.?, "type ")) {

            // find builtins
            const found = find_builtin(command.?[5..]);
            if (found) {
                try stdout.interface.print("{s} is a shell builtin\n", .{command.?[5..]});
                continue;
            }

            // TODO: find executables later

            try stdout.interface.print("{s}: not found\n", .{command.?[5..]});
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

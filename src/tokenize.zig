const std = @import("std");

pub fn tokenize(allocator: std.mem.Allocator, rest: []const u8) ![][]const u8 {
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

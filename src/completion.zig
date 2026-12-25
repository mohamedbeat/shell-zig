const std = @import("std");
const registry = @import("registry.zig");

var io: std.Io = undefined;
var env: *std.process.Environ.Map = undefined;
var arena_alloc: std.mem.Allocator = undefined;
pub fn init(
    allocator: std.mem.Allocator,
    // io ofc named like this (i) coz i already have io here so mb bro for confusion ig
    i: std.Io,
    e: *std.process.Environ.Map,
) void {
    this.io = i;
    this.arena_alloc = allocator;
    this.env = e;
}
const this = @This();

const Generator = *const fn ([*:0]const u8, c_int) callconv(.c) ?[*:0]u8;
const Completer = *const fn ([*:0]const u8, c_int, c_int) callconv(.c) ?[*]?[*:0]u8;

// extern fn add_history(line: [*:0]const u8) void;
pub extern fn readline(prompt: [*:0]const u8) ?[*:0]u8;
pub extern fn rl_completion_matches(text: [*:0]const u8, gen: Generator) ?[*]?[*:0]u8;
pub extern fn strdup(s: [*:0]const u8) ?[*:0]u8;
pub extern var rl_attempted_completion_function: ?Completer;
pub extern var rl_attempted_completion_over: c_int;
extern fn rl_ding() void;

var matches: std.ArrayList([*:0]u8) = .empty;
var gen_idx: usize = 0;

pub fn generator(text: [*:0]const u8, state: c_int) callconv(.c) ?[*:0]u8 {
    const prefix = std.mem.span(text);
    if (state == 0) {
        matches.clearRetainingCapacity();
        gen_idx = 0;

        for (registry.builtins) |b| {
            if (!std.mem.startsWith(u8, b.name, prefix)) continue;
            const d = strdup(b.name.ptr) orelse continue;
            matches.append(arena_alloc, d) catch {};
        }

        const path = env.get("PATH") orelse "";
        var dirs = std.mem.splitScalar(u8, path, ':');
        while (dirs.next()) |dir| {
            var d = std.Io.Dir.openDirAbsolute(io, dir, .{ .iterate = true }) catch continue;
            defer d.close(io);

            // std.debug.print("im here\n", .{});

            var it = d.iterate();
            while (it.next(io) catch null) |entry| {
                if (entry.name.len == 0 or entry.name[0] == '.') continue;
                if (!std.mem.startsWith(u8, entry.name, prefix)) continue;
                if (registry.isBuiltin(entry.name)) continue;
                if (!isExecutable(dir, entry.name)) continue;

                const urmom = std.fmt.allocPrintSentinel(arena_alloc, "{s}", .{entry.name}, 0) catch continue;
                const durmom = strdup(urmom.ptr) orelse continue;
                matches.append(arena_alloc, durmom) catch {};
            }
        }
    }

    if (gen_idx >= matches.items.len) return null;
    const m = matches.items[gen_idx];
    gen_idx += 1;
    return m;
}

pub fn completer(text: [*:0]const u8, start: c_int, _: c_int) callconv(.c) ?[*]?[*:0]u8 {
    if (start != 0) return null; // arguments: default filename completion
    rl_attempted_completion_over = 1; // no filenames for the command name
    const m = rl_completion_matches(text, generator);
    if (m == null) {
        rl_ding();
    }

    return m;
}

fn isExecutable(dir: []const u8, name: []const u8) bool {
    const full = std.fmt.allocPrint(arena_alloc, "{s}/{s}", .{ dir, name }) catch return false;
    const f = std.Io.Dir.openFileAbsolute(io, full, .{}) catch return false;
    defer f.close(io);
    const st = f.stat(io) catch return false;
    return st.permissions.toMode() & 0o111 != 0;
}

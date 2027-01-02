const std = @import("std");
const registry = @import("registry.zig");
const redirect = @import("redirect.zig");
const parser = @import("parser.zig");
const jobs = @import("builtins/jobs.zig");

pub const Outcome = enum { @"continue", exit };

const OpenedRedirects = struct {
    out: ?std.Io.File = null,
    err: ?std.Io.File = null,

    fn close(self: *OpenedRedirects, io: std.Io) void {
        if (self.out) |f| f.close(io);
        if (self.err) |f| f.close(io);
    }
};

pub fn execute(
    allocator: std.mem.Allocator,
    io: std.Io,
    ctx: *registry.Context,
    cmd: parser.Command,
) !Outcome {
    var opened = (try openRedirects(io, ctx, cmd)) orelse return .@"continue";
    defer opened.close(io);

    if (registry.lookup(cmd.name)) |builtin| {
        return runBuiltin(allocator, io, ctx, builtin, cmd, &opened);
    }
    return runExternal(allocator, io, ctx, cmd, &opened);
}

fn openRedirects(
    io: std.Io,
    ctx: *registry.Context,
    cmd: parser.Command,
) !?OpenedRedirects {
    var opened: OpenedRedirects = .{};

    if (cmd.out) |r| {
        opened.out = redirect.open(io, r) catch |e| {
            try ctx.stdout.interface.print(
                "Failed to open file {s}: {s}\n",
                .{ r.path, @errorName(e) },
            );
            return null;
        };
    }

    if (cmd.err) |r| {
        opened.err = redirect.open(io, r) catch |e| {
            opened.close(io);
            try ctx.stdout.interface.print(
                "Failed to open file {s}: {s}\n",
                .{ r.path, @errorName(e) },
            );
            return null;
        };
    }

    return opened;
}

fn runBuiltin(
    allocator: std.mem.Allocator,
    io: std.Io,
    ctx: *registry.Context,
    builtin: *const registry.Builtin,
    cmd: parser.Command,
    opened: *const OpenedRedirects,
) !Outcome {
    const saved_stdout = ctx.stdout;
    defer ctx.stdout = saved_stdout;

    var redirected_writer: std.Io.File.Writer = undefined;
    if (opened.out) |f| {
        // Streaming writer: writes follow the shared fd position, which
        // redirect.open already moved to EOF for append redirections.
        redirected_writer = f.writerStreaming(io, &.{});
        ctx.stdout = &redirected_writer;
    }

    const result = builtin.run(allocator, io, ctx, cmd.args) catch |e| {
        // Restore before reporting so the failure lands on the real terminal.
        ctx.stdout = saved_stdout;
        try ctx.stdout.interface.print(
            "Failed to run {s}: {s}\n",
            .{ cmd.name, @errorName(e) },
        );
        return .@"continue";
    };

    return switch (result) {
        .@"continue" => .@"continue",
        .exit => .exit,
    };
}

fn runExternal(
    allocator: std.mem.Allocator,
    io: std.Io,
    ctx: *registry.Context,
    cmd: parser.Command,
    opened: *const OpenedRedirects,
) !Outcome {
    const resolved_path = registry.resolveBinary(io, allocator, ctx.envs, cmd.name) catch |e| {
        try ctx.stdout.interface.print(
            "Failed to run {s}: {s}\n",
            .{ cmd.name, @errorName(e) },
        );
        return .@"continue";
    } orelse {
        try ctx.stdout.interface.print("{s}: command not found\n", .{cmd.name});
        return .@"continue";
    };

    var argv: std.ArrayList([]const u8) = .empty;
    try argv.append(allocator, resolved_path);
    try argv.appendSlice(allocator, cmd.args);

    var opts: std.process.SpawnOptions = .{
        .argv = argv.items,
        .exe = .detect,
    };

    if (opened.out) |f| opts.stdout = .{ .file = f };
    if (opened.err) |f| opts.stderr = .{ .file = f };

    var child = std.process.spawn(io, opts) catch |e| {
        try ctx.stdout.interface.print(
            "Failed to run {s}: {s}\n",
            .{ cmd.name, @errorName(e) },
        );
        return .@"continue";
    };

    if (cmd.isBackground) {
        try ctx.stdout.interface.print("[{d}] {d}\n", .{ jobs.next_jobs_id, child.id.? });
        try ctx.stdout.interface.flush();
        jobs.next_jobs_id += 1;
    } else {
        _ = try child.wait(io);
    }
    return .@"continue";
}

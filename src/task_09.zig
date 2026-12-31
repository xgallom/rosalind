//!
//! https://rosalind.info/problems/subs/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "09";
const Data = std.ArrayList(u8);

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const aa = init.arena.allocator();
    const args = try init.minimal.args.toSlice(aa);

    var file_name: []const u8 = undefined;
    if (args.len > 1) {
        file_name = try std.fmt.allocPrint(aa, "data/{s}.txt", .{args[1]});
    } else {
        file_name = try std.fmt.allocPrint(aa, "data/task_{s}.txt", .{task});
    }

    log.info("Rosalind task {s}", .{task});
    for (args[1..], 1..) |arg, n| log.info("arg {}: {s}", .{ n, arg });

    var data: [2]Data = @splat(.empty);
    defer for (&data) |*d| d.deinit(gpa);
    try readFile(file_name, io, gpa, &data);
    const t_start = std.Io.Timestamp.now(io, .awake);

    if (!ros.dnaValidate(data[0].items)) fatal("Invalid DNA code: {s}", .{data[0].items});
    if (!ros.dnaValidate(data[1].items)) fatal("Invalid DNA code: {s}", .{data[1].items});
    var items: std.ArrayList(usize) = .empty;
    defer items.deinit(gpa);
    {
        var start: usize = 0;
        while (std.mem.findPos(u8, data[0].items, start, data[1].items)) |idx| {
            try items.append(gpa, idx + 1); // 1-based indexing lol
            start = idx + 1;
        }
    }
    log.info("Occurences: {f}", .{OutFormat{ .items = items.items }});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, data: *[2]Data) !void {
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var buf: [1 << 14]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        if (data[0].items.len != 0) {
            try data[1].appendSlice(gpa, line);
        } else {
            try data[0].appendSlice(gpa, line);
        }
    }
}

const OutFormat = struct {
    items: []const usize,

    pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
        for (self.items) |idx| try writer.print("{} ", .{idx});
    }
};

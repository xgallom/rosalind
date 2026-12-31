//!
//! https://rosalind.info/problems/mprt/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "16";
const max_ids = 15;
const Data = std.ArrayList([]const u8);

const match: ros.Motif = .init(&.{
    .seq("N"),
    .not("P"),
    .any("ST"),
    .not("P"),
});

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

    var data: Data = .empty;
    defer data.deinit(gpa);
    try readFile(file_name, io, gpa, aa, &data);
    var seqs = try ros.fetchFASTA(gpa, aa, io, data.items);
    defer seqs.deinit(gpa);
    const t_start = std.Io.Timestamp.now(io, .awake);

    const results = try gpa.alloc(std.ArrayList(usize), data.items.len);
    for (results) |*result| result.* = .empty;
    defer {
        for (results) |*result| result.deinit(gpa);
        gpa.free(results);
    }
    for (seqs.items, results) |seq, *result| {
        var start_idx: usize = 0;
        while (match.find(seq.data, start_idx)) |idx| {
            try result.append(gpa, idx);
            start_idx = idx + 1;
        }
    }
    log.info("Matches:\n{f}", .{OutFormat{ .ids = data.items, .results = results }});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, aa: Allocator, data: *Data) !void {
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var buf: [1 << 10]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        try data.append(gpa, try aa.dupe(u8, line));
    }
}

const OutFormat = struct {
    ids: []const []const u8,
    results: []const std.ArrayList(usize),

    pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
        assert(self.ids.len == self.results.len);
        for (self.ids, self.results) |id, result| {
            if (result.items.len == 0) continue;
            try writer.print("{s}\n", .{id});
            for (result.items) |item| try writer.print("{} ", .{item + 1});
            try writer.writeByte('\n');
        }
    }
};

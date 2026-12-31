//!
//! https://rosalind.info/problems/mrna/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "17";
const mod = 1_000_000;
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

    var data: Data = .empty;
    defer data.deinit(gpa);
    try readFile(file_name, io, gpa, &data);
    const t_start = std.Io.Timestamp.now(io, .awake);

    try data.append(gpa, ros.AMINO_TERM);
    const result = ros.codonCombinationsFromAmino(data.items, mod);
    log.info("Codon Combinations for Protein String: {}", .{result});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, data: *Data) !void {
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var buf: [1 << 14]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        try data.appendSlice(gpa, line);
    }
}

const OutFormat = struct {
    freqs: *const [256]u8,

    pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
        for (0..256) |c| {
            if (self.freqs[c] == 0) continue;
            try writer.print("map['{c}'] = {};\n", .{ @as(u8, @intCast(c)), self.freqs[c] });
        }
    }
};

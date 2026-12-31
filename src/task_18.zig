//!
//! https://rosalind.info/problems/orf/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "18";
const Data = ros.FASTA;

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
    const t_start = std.Io.Timestamp.now(io, .awake);

    for (data.items) |item| if (!ros.dnaValidate(item.data)) fatal("Invalid DNA code: {s}", .{item.data});
    assert(data.items.len == 1);
    const dna = data.items[0].data;
    const rnas: [2][]u8 = .{ try gpa.alloc(u8, dna.len), try gpa.alloc(u8, dna.len) };
    defer for (rnas) |rna| gpa.free(rna);
    {
        const dna_rc = try gpa.alloc(u8, dna.len);
        defer gpa.free(dna_rc);
        ros.dnaReverseComplement(dna_rc, dna);
        if (!ros.dnaValidate(dna_rc)) fatal("Invalid DNA code: {s}", .{dna_rc});
        ros.rnaFromDna(rnas[0], dna);
        if (!ros.rnaValidate(rnas[0])) fatal("Invalid RNA code: {s}", .{rnas[0]});
        ros.rnaFromDna(rnas[1], dna_rc);
        if (!ros.rnaValidate(rnas[1])) fatal("Invalid RNA code: {s}", .{rnas[1]});
    }
    var results: std.StringArrayHashMapUnmanaged(void) = .empty;
    defer results.deinit(gpa);
    {
        const codons_buf = try gpa.alloc(u6, ros.codonsCapacityFromRnaLength(rnas[0].len));
        defer gpa.free(codons_buf);
        const aa_buf = try gpa.alloc(u8, codons_buf.len);
        defer gpa.free(aa_buf);
        for (rnas) |rna| {
            for (&ros.rnaReadingFrames(rna)) |rf| {
                const codons = codons_buf[0..try ros.codonsLengthFromRnaLength(rf.len)];
                ros.codonsFromRna(codons, rf);
                var start: usize = 0;
                while (ros.codonsNextOpenFrame(codons, start)) |idx| {
                    if (ros.aminoFromCodons(aa_buf, codons[idx..])) |aa_len| {
                        if (aa_len > 0) {
                            const e = try results.getOrPut(gpa, aa_buf[0..aa_len]);
                            if (!e.found_existing) e.key_ptr.* = try aa.dupe(u8, aa_buf[0..aa_len]);
                        }
                    }
                    start = idx + 1;
                }
            }
        }
    }
    log.info("Protein Strings:\n{f}", .{OutFormat{ .items = results.keys() }});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, aa: Allocator, data: *Data) !void {
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var i: Data.Inserter = try .initCapacity(gpa, 100);
    defer i.deinit(gpa);

    var buf: [1 << 14]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        try i.decode(gpa, aa, line);
    }
    data.* = try i.finish(gpa, aa);
}

const OutFormat = struct {
    items: []const []const u8,

    pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
        for (self.items) |item| try writer.print("{s}\n", .{item});
    }
};

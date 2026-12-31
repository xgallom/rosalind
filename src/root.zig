//!
//! ros - Bioninformatics Toolkit
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;
const log = std.log.scoped(.ros);

pub const AMINO_TERM: u8 = std.math.maxInt(u8);
pub const RNA_PER_CODON = 3;

pub fn dnaValidate(data: []const u8) bool {
    return for (data) |c| {
        switch (c) {
            'A', 'C', 'G', 'T' => {},
            else => break false,
        }
    } else true;
}

pub fn rnaValidate(data: []const u8) bool {
    return for (data) |c| {
        switch (c) {
            'A', 'C', 'G', 'U' => {},
            else => break false,
        }
    } else true;
}

pub fn codonsValidate(data: []const u8) bool {
    return for (data) |c| {
        if (c >= 1 << 6) break false;
    } else true;
}

pub fn aminoValidate(data: []const u8) bool {
    for (data) |c| {
        if (c < 'A' or c > 'Z') return false;
        for ("BJOUXZ") |x| if (c == x) return false;
    }
    return true;
}

pub fn dnaCounts(data: []const u8) [4]u64 {
    const index = comptime blk: {
        var index: [256]u8 = @splat(4);
        index['A'] = indexFromDna('A');
        index['C'] = indexFromDna('C');
        index['G'] = indexFromDna('G');
        index['T'] = indexFromDna('T');
        break :blk index;
    };
    var counts: [5]u64 = @splat(0);
    for (data) |c| counts[index[c]] += 1;
    assert(counts[4] == 0);
    return counts[0..4].*;
}

pub fn dnaReverseComplement(dst: []u8, src: []const u8) void {
    const map = comptime blk: {
        var map: [256]u8 = @splat(0);
        map['A'] = 'T';
        map['C'] = 'G';
        map['G'] = 'C';
        map['T'] = 'A';
        break :blk map;
    };
    assert(dst.len == src.len);
    for (dst, 0..) |*o, idx| {
        const r_idx = src.len - idx - 1;
        o.* = map[src[r_idx]];
    }
}

pub fn rnaFromDna(dst: []u8, src: []const u8) void {
    assert(dst.len == src.len);
    for (dst, src) |*o, c| o.* = if (c == 'T') 'U' else c;
}

pub fn rnaReadingFrames(data: []const u8) [RNA_PER_CODON][]const u8 {
    if (data.len < RNA_PER_CODON) return @splat(&.{});
    var result: [RNA_PER_CODON][]const u8 = undefined;
    for (&result, 0..) |*o, start| {
        const len = data.len - start;
        const end = len - (len % RNA_PER_CODON);
        o.* = data[start..][0..end];
    }
    return result;
}

pub fn rnaLengthFromCodonsLength(len: usize) usize {
    return len * RNA_PER_CODON;
}

pub fn computeGC(data: []const u8) f64 {
    var count: usize = 0;
    for (data) |c| count += @intFromBool((c | 0x04) == 'G');
    return @as(f64, @floatFromInt(count)) / @as(f64, @floatFromInt(data.len));
}

test computeGC {
    try std.testing.expectEqual(0, computeGC("ATU"));
    try std.testing.expectEqual(0.5, computeGC("ACGT"));
    try std.testing.expectEqual(1, computeGC("CG"));
}

pub fn codonsLengthFromRnaLength(len: usize) !usize {
    const div = len / RNA_PER_CODON;
    const mod = len % RNA_PER_CODON;
    if (mod != 0) return error.InvalidLength;
    return div;
}

test codonsLengthFromRnaLength {
    try std.testing.expectEqual(0, codonsLengthFromRnaLength(0));
    try std.testing.expectEqual(3, codonsLengthFromRnaLength(9));
    try std.testing.expectError(error.InvalidLength, codonsLengthFromRnaLength(10));
    try std.testing.expectError(error.InvalidLength, codonsLengthFromRnaLength(11));
}

pub fn codonsCapacityFromRnaLength(len: usize) usize {
    return @divCeil(len, RNA_PER_CODON);
}

test codonsCapacityFromRnaLength {
    try std.testing.expectEqual(0, codonsCapacityFromRnaLength(0));
    try std.testing.expectEqual(3, codonsCapacityFromRnaLength(9));
    try std.testing.expectEqual(4, codonsCapacityFromRnaLength(10));
    try std.testing.expectEqual(4, codonsCapacityFromRnaLength(11));
}

pub fn codonFromRna(c: [RNA_PER_CODON]u8) u6 {
    comptime assert(RNA_PER_CODON == 3);
    return @intCast((indexFromDna(c[0]) << 4) | (indexFromDna(c[1]) << 2) | indexFromDna(c[2]));
}

pub fn codonsFromRna(dst: []u6, src: []const u8) void {
    assert(src.len % RNA_PER_CODON == 0);
    const cdns: []const [RNA_PER_CODON]u8 = @ptrCast(src);
    assert(dst.len == cdns.len);
    for (dst, cdns) |*o, c| o.* = codonFromRna(c);
}

pub fn codonsNextOpenFrame(data: []const u6, start_idx: usize) ?usize {
    const aug = comptime codonFromRna("AUG".*);
    return std.mem.findScalarPos(u6, data, start_idx, aug);
}

pub fn codonCombinationsFromAmino(src: []const u8, comptime mod: ?comptime_int) u64 {
    const TRM = AMINO_TERM;
    const map = comptime blk: {
        var map: [256]u8 = @splat(0);
        map['A'] = 4;
        map['C'] = 2;
        map['D'] = 2;
        map['E'] = 2;
        map['F'] = 2;
        map['G'] = 4;
        map['H'] = 2;
        map['I'] = 3;
        map['K'] = 2;
        map['L'] = 6;
        map['M'] = 1;
        map['N'] = 2;
        map['P'] = 4;
        map['Q'] = 2;
        map['R'] = 6;
        map['S'] = 6;
        map['T'] = 4;
        map['V'] = 4;
        map['W'] = 1;
        map['Y'] = 2;
        map[TRM] = 3;
        break :blk map;
    };
    if (src.len == 0) return 0;
    var result: u64 = 1;
    for (src) |a| {
        if (mod) |m| {
            result = (result * map[a]) % m;
        } else result *= map[a];
    }
    return result;
}

pub fn aminoFromCodons(dst: []u8, src: []const u6) ?usize {
    const TRM = AMINO_TERM;
    const map = [1 << 6]u8{
        'K', 'N', 'K', 'N',
        'T', 'T', 'T', 'T',
        'R', 'S', 'R', 'S',
        'I', 'I', 'M', 'I',

        'Q', 'H', 'Q', 'H',
        'P', 'P', 'P', 'P',
        'R', 'R', 'R', 'R',
        'L', 'L', 'L', 'L',

        'E', 'D', 'E', 'D',
        'A', 'A', 'A', 'A',
        'G', 'G', 'G', 'G',
        'V', 'V', 'V', 'V',

        TRM, 'Y', TRM, 'Y',
        'S', 'S', 'S', 'S',
        TRM, 'C', 'W', 'C',
        'L', 'F', 'L', 'F',
    };
    assert(dst.len >= src.len);
    for (dst[0..src.len], src, 0..) |*o, c, idx| {
        const a = map[c];
        if (a == TRM) return idx;
        o.* = a;
    }
    return null;
}

pub fn profileFromDna(profile: *const MatrixT(u32), dna: *const MatrixT(u8)) void {
    assert(profile.rows == 4);
    assert(profile.cols == dna.cols);
    const dst = [4][]u32{ profile.row(0), profile.row(1), profile.row(2), profile.row(3) };
    const vector_len = MatrixT(u8).vector_len;
    const Bases = @Vector(vector_len, u8);
    const Counts = @Vector(vector_len, u32);
    const chunk_count = dna.cols / vector_len;
    const tail_start = chunk_count * vector_len;
    for (0..dna.rows) |row| {
        for (dna.vecRow(row)[0..chunk_count], 0..) |bases, chunk| {
            for (dst, "ACGT") |counts, base| {
                const lanes = counts[chunk * vector_len ..][0..vector_len];
                const match = bases == @as(Bases, @splat(base));
                lanes.* = @as(Counts, lanes.*) + @intFromBool(match);
            }
        }
        for (dna.row(row)[tail_start..], tail_start..) |c, col| {
            for (dst, "ACGT") |counts, base| counts[col] += @intFromBool(c == base);
        }
    }
}

pub fn consensusFromProfile(dst: []u8, profile: *const MatrixT(u32)) void {
    assert(profile.rows == 4);
    assert(dst.len == profile.cols);
    const vector_len = MatrixT(u32).vector_len;
    const Bases = @Vector(vector_len, u8);
    const Counts = @Vector(vector_len, u32);
    const chunk_count = profile.cols / vector_len;
    const tail_start = chunk_count * vector_len;
    const src = [4][]const u32{ profile.row(0), profile.row(1), profile.row(2), profile.row(3) };
    const src_vec = [4][]const Counts{
        profile.vecRow(0)[0..chunk_count],
        profile.vecRow(1)[0..chunk_count],
        profile.vecRow(2)[0..chunk_count],
        profile.vecRow(3)[0..chunk_count],
    };
    const dst_arr: [][vector_len]u8 = @ptrCast(dst[0..tail_start]);
    for (dst_arr, 0..) |*o, chunk| {
        var max_counts: Counts = src_vec[0][chunk];
        var max_bases: Bases = @splat('A');
        for ("CGT", 1..) |base, row| {
            const counts = src_vec[row][chunk];
            const pred = counts > max_counts;
            const bases: Bases = @splat(base);
            max_bases = @select(u8, pred, bases, max_bases);
            max_counts = @select(u32, pred, counts, max_counts);
        }
        o.* = max_bases;
        // If we want N when all columns are zero
        // o.* = @select(u8, max_counts == @as(Counts, @splat(0)), @as(Bases, @splat('N')), max_bases);
    }
    for (dst[tail_start..], tail_start..) |*o, col| {
        var max_count = src[0][col];
        var max_base: u8 = 'A';
        for ("CGT", 1..) |base, row| {
            const count = src[row][col];
            if (count > max_count) {
                max_base = base;
                max_count = count;
            }
        }
        o.* = max_base;
        // If we want N when all columns are zero
        // o.* = if (max_count == 0) 'N' else max_base;
    }
}

pub const overlap = struct {
    pub fn exact(suffix: []const u8, prefix: []const u8) bool {
        return std.mem.eql(u8, suffix, prefix);
    }

    pub fn map(
        edges: *const MatrixTV(u32, 2),
        dna: []const []const u8,
        overlap_len: usize,
        comptime overlapFn: fn (suffix: []const u8, prefix: []const u8) bool,
    ) u32 {
        assert(edges.rows == dna.len * dna.len);
        var end: u32 = 0;
        for (dna, 0..) |dna_from, from| {
            assert(overlap_len <= dna_from.len);
            const suffix_start = dna_from.len - overlap_len;
            const suffix = dna_from[suffix_start..];
            for (dna, 0..) |dna_to, to| {
                if (from == to) continue;
                assert(overlap_len <= dna_to.len);
                const prefix = dna_to[0..overlap_len];
                assert(prefix.len == suffix.len);
                if (!overlapFn(suffix, prefix)) continue;
                const o: *[2]u32 = @ptrCast(edges.row(end));
                o.* = .{ @intCast(from), @intCast(to) };
                end += 1;
            }
        }
        return end;
    }
};

inline fn indexFromDna(c: u8) u8 {
    return ((c >> 1) ^ (c >> 2)) & 0x03;
}

test indexFromDna {
    try std.testing.expectEqual(0, indexFromDna('A'));
    try std.testing.expectEqual(1, indexFromDna('C'));
    try std.testing.expectEqual(2, indexFromDna('G'));
    try std.testing.expectEqual(3, indexFromDna('T'));
    try std.testing.expectEqual(3, indexFromDna('U'));
}

pub fn longestCommonSubslice(comptime T: type, data: []const []const T) []const T {
    if (data.len == 0) return &.{};
    const needle_idx = findShortest(T, data);
    const needle_src = data[needle_idx];
    var max_needle: []const T = needle_src[0..0];
    for (0..needle_src.len) |start| {
        while (max_needle.len < needle_src.len - start) {
            const needle = needle_src[start..][0 .. max_needle.len + 1];
            if (!allContain(T, data, needle, needle_idx)) break;
            max_needle = needle;
        }
    }
    return max_needle;
}

pub fn allContain(comptime T: type, data: []const []const T, needle: []const T, skip_idx: usize) bool {
    for (data, 0..) |haystack, idx| {
        if (idx == skip_idx) continue;
        if (std.mem.find(T, haystack, needle) == null) return false;
    }
    return true;
}

pub fn findShortest(comptime T: type, data: []const []const T) usize {
    assert(data.len > 0);
    var min = data[0].len;
    var min_idx: usize = 0;
    for (data[1..], 1..) |item, idx| {
        if (item.len < min) {
            min = item.len;
            min_idx = idx;
        }
    }
    return min_idx;
}

pub fn binomialCoefficient(comptime T: type, n: T, k: T) !T {
    if (k > n) return 0;
    if (k == 0 or k == n) return 1;

    // C(n, k) == C(n, n - k)
    const r = if (k > n - k) n - k else k;

    var result: T = 1;
    var i: T = 1;
    while (i <= r) : (i += 1) {
        const prod = try std.math.mul(T, result, n - i + 1);
        result = prod / i;
    }

    return result;
}

test binomialCoefficient {
    try std.testing.expectEqual(1, try binomialCoefficient(u64, 5, 0));
    try std.testing.expectEqual(10, try binomialCoefficient(u64, 5, 3));
    try std.testing.expectEqual(210, try binomialCoefficient(u64, 10, 4));
    try std.testing.expectEqual(0, try binomialCoefficient(u64, 3, 5));
    try std.testing.expectError(error.Overflow, binomialCoefficient(u64, 100, 50));
}

pub fn factorial(n: u64) u64 {
    const table: [21]u64 = comptime blk: {
        var table: [21]u64 = undefined;
        table[0] = 1;
        for (table[1..], 1..) |*value, m| value.* = table[m - 1] * m;
        break :blk table;
    };
    assert(n <= 21);
    return table[n];
}

test factorial {
    try std.testing.expectEqual(1, factorial(0));
    try std.testing.expectEqual(1, factorial(1));
    try std.testing.expectEqual(5040, factorial(7));
    try std.testing.expectEqual(2_432_902_008_176_640_000, factorial(20));
    try std.testing.expect(factorialComptime(21) > std.math.maxInt(u64));
}

pub fn factorialComptime(comptime N: comptime_int) comptime_int {
    comptime {
        assert(N >= 0);
        if (N == 0) return 1;
        var result = 1;
        for (2..N + 1) |i| result *= i;
        return result;
    }
}

test factorialComptime {
    try std.testing.expectEqual(1, factorialComptime(0));
    try std.testing.expectEqual(1, factorialComptime(1));
    try std.testing.expectEqual(5040, factorialComptime(7));
    try std.testing.expectEqual(2_432_902_008_176_640_000, factorialComptime(20));
    try std.testing.expectEqual(15_511_210_043_330_985_984_000_000, factorialComptime(25));
}

/// On overflow resets items and returns false
/// orderFn has to satisfy fn (l: T, r: T) std.math.Order
pub fn nextPermutation(comptime T: type, items: []T, comptime orderFn: anytype) bool {
    if (items.len < 2) return false;
    var i: usize = items.len - 2;
    while (orderFn(items[i], items[i + 1]).compare(.gte)) : (i -= 1) {
        if (i == 0) {
            std.mem.reverse(T, items);
            return false;
        }
    }
    var j: usize = items.len - 1;
    while (orderFn(items[j], items[i]).compare(.lte)) : (j -= 1) {}
    std.mem.swap(T, &items[i], &items[j]);
    std.mem.reverse(T, items[i + 1 ..]);
    return true;
}

test nextPermutation {
    var items: [3]u32 = .{ 1, 2, 3 };
    try std.testing.expect(nextPermutation(u32, &items, std.math.order));
    try std.testing.expectEqual(.{ 1, 3, 2 }, items);
    try std.testing.expect(nextPermutation(u32, &items, std.math.order));
    try std.testing.expectEqual(.{ 2, 1, 3 }, items);
    try std.testing.expect(nextPermutation(u32, &items, std.math.order));
    try std.testing.expectEqual(.{ 2, 3, 1 }, items);
    try std.testing.expect(nextPermutation(u32, &items, std.math.order));
    try std.testing.expectEqual(.{ 3, 1, 2 }, items);
    try std.testing.expect(nextPermutation(u32, &items, std.math.order));
    try std.testing.expectEqual(.{ 3, 2, 1 }, items);
    try std.testing.expect(!nextPermutation(u32, &items, std.math.order));
    try std.testing.expectEqual(.{ 1, 2, 3 }, items);
}

pub fn hammingDistance(comptime T: type, data: [2][]const T) usize {
    assert(data[0].len == data[1].len);
    var count: usize = 0;
    for (data[0], data[1]) |c0, c1| {
        if (c0 != c1) count += 1;
    }
    return count;
}

pub fn sum(comptime T: type, data: []const T) T {
    var result: T = 0;
    for (data) |v| result += v;
    return result;
}

pub const Allele = enum {
    dom, // A - dominant
    rec, // a - recessive

    pub const zero: @This() = .dom;
    pub const len = 2;

    pub fn fromUsize(v: usize) @This() {
        assert(v < len);
        return @fromBackingInt(@intCast(v));
    }

    pub fn index(al: @This()) u1 {
        return @backingInt(al);
    }
};

pub const Genotype = enum {
    dom, // AA - homozygous dominant
    het, // Aa - heterozygous
    rec, // aa - homozygous recessive

    pub const zero: @This() = .dom;
    pub const len = 3;

    pub fn fromUsize(v: usize) @This() {
        assert(v < len);
        return @fromBackingInt(@intCast(v));
    }

    pub fn index(gen: @This()) u2 {
        return @backingInt(gen);
    }

    pub fn next(cross: @This()) @This() {
        return .fromUsize((cross.index() + 1) % @This().len);
    }

    pub fn isDominant(gen: @This()) bool {
        return gen != .rec;
    }

    test isDominant {
        std.testing.expect(Genotype.dom.isDominant());
        std.testing.expect(Genotype.het.isDominant());
        std.testing.expect(!Genotype.rec.isDominant());
    }

    pub const Cross = enum {
        dom_dom, // AA x AA
        dom_het, // AA x Aa
        dom_rec, // AA x aa
        het_het, // Aa x Aa
        het_rec, // Aa x aa
        rec_rec, // aa x aa

        pub const zero: @This() = .dom_dom;
        pub const len = 6;

        pub fn fromUsize(v: usize) @This() {
            assert(v < @This().len);
            return @fromBackingInt(@intCast(v));
        }

        pub fn fromGenotypes(gens: [2]Genotype) @This() {
            const map: std.EnumArray(Genotype, std.EnumArray(Genotype, @This())) = .init(.{
                .dom = .init(.{ .dom = .dom_dom, .het = .dom_het, .rec = .dom_rec }),
                .het = .init(.{ .dom = .dom_het, .het = .het_het, .rec = .het_rec }),
                .rec = .init(.{ .dom = .dom_rec, .het = .het_rec, .rec = .rec_rec }),
            });
            return map.get(gens[0]).get(gens[1]);
        }

        test fromGenotypes {
            std.testing.expectEqual(Cross.dom_dom, Cross.fromGenotypes(.{ .dom, .dom }));
            std.testing.expectEqual(Cross.dom_het, Cross.fromGenotypes(.{ .dom, .het }));
            std.testing.expectEqual(Cross.dom_rec, Cross.fromGenotypes(.{ .dom, .rec }));
            std.testing.expectEqual(Cross.dom_het, Cross.fromGenotypes(.{ .het, .dom }));
            std.testing.expectEqual(Cross.het_het, Cross.fromGenotypes(.{ .het, .het }));
            std.testing.expectEqual(Cross.het_rec, Cross.fromGenotypes(.{ .het, .rec }));
            std.testing.expectEqual(Cross.dom_rec, Cross.fromGenotypes(.{ .rec, .dom }));
            std.testing.expectEqual(Cross.het_rec, Cross.fromGenotypes(.{ .rec, .het }));
            std.testing.expectEqual(Cross.rec_rec, Cross.fromGenotypes(.{ .rec, .rec }));
        }

        pub fn index(cross: @This()) u3 {
            return @backingInt(cross);
        }

        pub fn next(cross: @This()) @This() {
            return .fromUsize((cross.index() + 1) % @This().len);
        }

        pub fn probabilities(cross: @This()) std.EnumArray(Genotype, f64) {
            const map: std.EnumArray(@This(), std.EnumArray(Genotype, f64)) = .init(.{
                .dom_dom = .init(.{ .dom = 1.00, .het = 0.00, .rec = 0.00 }),
                .dom_het = .init(.{ .dom = 0.50, .het = 0.50, .rec = 0.00 }),
                .dom_rec = .init(.{ .dom = 0.00, .het = 1.00, .rec = 0.00 }),
                .het_het = .init(.{ .dom = 0.25, .het = 0.50, .rec = 0.25 }),
                .het_rec = .init(.{ .dom = 0.00, .het = 0.50, .rec = 0.50 }),
                .rec_rec = .init(.{ .dom = 0.00, .het = 0.00, .rec = 1.00 }),
            });
            return map.get(cross);
        }

        pub fn probability(cross: @This(), comptime target: Allele) f64 {
            const dom_map: std.EnumArray(@This(), f64) = .init(.{
                .dom_dom = 1.00,
                .dom_het = 1.00,
                .dom_rec = 1.00,
                .het_het = 0.75,
                .het_rec = 0.50,
                .rec_rec = 0.00,
            });
            return switch (target) {
                .dom => dom_map.get(cross),
                .rec => 1.00 - dom_map.get(cross),
            };
        }
    };
};

pub const MatchSequence = struct {
    items: []const Item = &.{},

    pub const Item = struct {
        type: Type,
        data: []const u8,

        pub const Type = enum {
            seq,
            not,
            any,
        };

        pub fn seq(data: []const u8) @This() {
            return .{ .type = .seq, .data = data };
        }

        pub fn not(data: []const u8) @This() {
            return .{ .type = .not, .data = data };
        }

        pub fn any(data: []const u8) @This() {
            return .{ .type = .any, .data = data };
        }

        pub fn length(self: @This()) usize {
            return switch (self.type) {
                .seq => self.data.len,
                else => 1,
            };
        }

        fn match(self: @This(), buf: *[]const u8) bool {
            switch (self.type) {
                .seq => {
                    assert(buf.len >= self.data.len);
                    defer buf.* = buf.*[self.data.len..];
                    return std.mem.eql(u8, self.data, buf.*[0..self.data.len]);
                },
                .not => {
                    assert(buf.len > 0);
                    defer buf.* = buf.*[1..];
                    return std.mem.findScalar(u8, self.data, buf.*[0]) == null;
                },
                .any => {
                    assert(buf.len > 0);
                    defer buf.* = buf.*[1..];
                    return std.mem.findScalar(u8, self.data, buf.*[0]) != null;
                },
            }
        }
    };

    pub fn init(items: []const Item) @This() {
        return .{ .items = items };
    }

    pub fn length(self: @This()) usize {
        var result: usize = 0;
        for (self.items) |item| result += item.length();
        return result;
    }

    pub fn find(self: @This(), haystack: []const u8, start_idx: usize) ?usize {
        if (start_idx >= haystack.len) return null;
        const slice = haystack[start_idx..];
        const len = self.length();
        if (len > slice.len) return null;
        for (0..slice.len - len + 1) |start| {
            if (self.match(slice[start..][0..len])) return start_idx + start;
        }
        return null;
    }

    fn match(self: @This(), slice: []const u8) bool {
        var buf = slice;
        for (self.items) |item| if (!item.match(&buf)) return false;
        assert(buf.len == 0);
        return true;
    }
};

/// Fast matching for sequences up to 64 bytes
pub const Motif = struct {
    // Bit i of accept[c] is set if byte c is valid at pattern position i.
    accept: [256]u64,
    len: u32,

    pub fn init(items: []const MatchSequence.Item) @This() {
        @setEvalBranchQuota(100000);
        var self: @This() = .{ .accept = @splat(0), .len = 0 };
        for (items) |item| switch (item.type) {
            .seq => for (item.data) |c| self.append((&c)[0..1], false),
            .any => self.append(item.data, false),
            .not => self.append(item.data, true),
        };
        assert(self.len > 0);
        return self;
    }

    fn append(self: *@This(), set: []const u8, negate: bool) void {
        assert(self.len < 64);
        const bit = @as(u64, 1) << @intCast(self.len);
        for (&self.accept, 0..) |*mask, byte| {
            const contained = std.mem.findScalar(u8, set, @intCast(byte)) != null;
            if (contained != negate) mask.* |= bit;
        }
        self.len += 1;
    }

    pub fn find(self: *const @This(), haystack: []const u8, start_index: usize) ?usize {
        if (start_index >= haystack.len) return null;
        const last = @as(u64, 1) << @intCast(self.len - 1);
        var state: u64 = 0;
        for (haystack[start_index..], start_index..) |c, index| {
            state = ((state << 1) | 1) & self.accept[c];
            if (state & last != 0) return index + 1 - self.len;
        }
        return null;
    }
};

pub fn MatrixT(comptime T: type) type {
    return MatrixTV(T, null);
}

pub fn MatrixTV(comptime T: type, comptime VL: ?comptime_int) type {
    return struct {
        values: []align(alignment) T,
        rows: u32,
        cols: u32,
        stride: u32,

        pub const vector_len = VL orelse (std.simd.suggestVectorLength(T) orelse 1);
        const row_granularity = vector_len;
        const row_alignment = @alignOf(@Vector(vector_len, T));
        const alignment = @max(std.atomic.cache_line, row_alignment);

        pub fn init(gpa: std.mem.Allocator, rows: u32, cols: u32) !@This() {
            assert(rows > 0);
            assert(cols > 0);
            const stride = std.mem.alignForward(u32, cols, row_granularity);
            const count = @as(usize, rows) * stride;
            const values = try gpa.alignedAlloc(T, .fromByteUnits(alignment), count);
            @memset(values, 0);
            return .{ .values = values, .rows = rows, .cols = cols, .stride = stride };
        }

        pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
            gpa.free(self.values);
            self.* = undefined;
        }

        pub fn row(self: *const @This(), index: usize) []align(row_alignment) T {
            assert(index < self.rows);
            const start = index * self.stride;
            return @alignCast(self.values[start..][0..self.cols]);
        }

        pub fn strideRow(self: *const @This(), index: usize) []align(row_alignment) T {
            assert(index < self.rows);
            const start = index * self.stride;
            return @alignCast(self.values[start..][0..self.stride]);
        }

        pub fn vecRow(self: *const @This(), index: usize) []@Vector(vector_len, T) {
            return @ptrCast(self.strideRow(index));
        }

        pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
            for (0..self.rows) |idx| {
                for (self.row(idx)) |v| try writer.print("{} ", .{v});
                try writer.writeByte('\n');
            }
        }
    };
}

pub fn fetchFASTA(gpa: Allocator, aa: Allocator, io: std.Io, items: []const []const u8) !FASTA {
    var client: std.http.Client = .{
        .allocator = gpa,
        .io = io,
    };
    defer client.deinit();
    var i: FASTA.Inserter = try .initCapacity(gpa, items.len);
    defer i.deinit(gpa);
    var body = std.Io.Writer.Allocating.init(gpa);
    defer body.deinit();
    for (items) |id| {
        const end = std.mem.findScalar(u8, id, '_') orelse id.len;
        const accession = id[0..end];
        const url = try std.fmt.allocPrint(aa, "https://www.uniprot.org/uniprot/{s}.fasta", .{accession});
        log.debug("fetching {s}", .{url});
        body.clearRetainingCapacity();
        const response = try client.fetch(.{
            .location = .{ .url = url },
            .response_writer = &body.writer,
        });
        if (response.status != .ok) return error.ResponseNotOK;
        var reader = std.Io.Reader.fixed(body.written());
        while (try reader.takeDelimiter('\n')) |line| try i.decode(gpa, aa, line);
    }
    return i.finish(gpa, aa);
}

pub const FASTA = struct {
    items: []Item = &.{},

    pub const empty: @This() = .{};

    pub const Item = struct {
        label: []const u8 = &.{},
        data: []const u8 = &.{},

        pub const empty: @This() = .{};
        pub const Order = enum { asc, desc };

        fn lessThan(comptime order: Order) fn (ctx: void, lhs: Item, rhs: Item) bool {
            return struct {
                fn impl(_: void, lhs: Item, rhs: Item) bool {
                    return switch (order) {
                        .asc => std.mem.lessThan(u8, lhs.label, rhs.label),
                        .desc => std.mem.lessThan(u8, rhs.label, lhs.label),
                    };
                }
            }.impl;
        }
    };

    pub fn deinit(self: *@This(), gpa: Allocator) void {
        gpa.free(self.items);
        self.* = .{};
    }

    pub const Inserter = struct {
        items: std.ArrayList(Item) = .empty,
        data: std.ArrayList(u8) = .empty,

        pub fn initCapacity(gpa: Allocator, capacity: usize) !@This() {
            return .{ .items = try .initCapacity(gpa, capacity) };
        }

        pub fn deinit(self: *@This(), gpa: Allocator) void {
            self.items.deinit(gpa);
            self.data.deinit(gpa);
        }

        pub fn ensureCapacity(self: *@This(), gpa: Allocator) !void {
            assert(self.items.items.len <= self.items.capacity);
            if (self.items.capacity == self.items.items.len) {
                try self.items.ensureTotalCapacity(gpa, self.items.capacity + 1);
            }
        }

        pub fn decode(self: *@This(), gpa: Allocator, aa: Allocator, line: []const u8) !void {
            if (line[0] == '>') {
                if (self.items.items.len > 0) try self.fillLastItem(aa);
                const item = try self.items.addOneBounded();
                item.* = .{ .label = try aa.dupe(u8, line[1..]) };
            } else try self.data.appendSlice(gpa, line);
        }

        pub fn finish(self: *@This(), gpa: Allocator, aa: Allocator) !FASTA {
            try self.fillLastItem(aa);
            return .{ .items = try self.items.toOwnedSlice(gpa) };
        }

        fn fillLastItem(self: *@This(), aa: Allocator) !void {
            assert(self.items.items.len > 0);
            assert(self.data.items.len > 0);
            const item = &self.items.items[self.items.items.len - 1];
            assert(item.data.len == 0);
            item.data = try aa.dupe(u8, self.data.items);
            self.data.clearRetainingCapacity();
        }
    };

    pub fn sort(self: *const @This(), comptime order: Item.Order) void {
        std.mem.sort(Item, self.items, {}, Item.lessThan(order));
    }

    pub fn data(self: *const @This(), gpa: Allocator) ![][]const u8 {
        const dna = try gpa.alloc([]const u8, self.items.len);
        for (dna, self.items) |*o, item| o.* = item.data;
        return dna;
    }

    pub fn matrix(self: *@This(), gpa: Allocator) !MatrixT(u8) {
        var cols: usize = 0;
        for (self.items) |item| {
            if (cols == 0) cols = item.data.len;
            if (item.data.len != cols) return error.DataLengthMismatch;
        }
        var m: MatrixT(u8) = try .init(gpa, @intCast(self.items.len), @intCast(cols));
        for (self.items, 0..) |item, row| @memcpy(m.row(row), item.data);
        return m;
    }
};

pub const fmt = struct {
    pub fn parseInts(comptime T: type, comptime N: comptime_int, line: []const u8) ![N]T {
        var results: [N]T = undefined;
        var iter = std.mem.splitScalar(u8, line, ' ');
        inline for (0..N) |n| {
            const str = iter.next() orelse return error.EndOfLine;
            results[n] = try std.fmt.parseInt(T, str, 10);
        }
        return results;
    }
};

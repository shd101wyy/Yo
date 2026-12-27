const std = @import("std");
pub fn main() !void {
    const gpa = std.heap.page_allocator;
    var words: std.ArrayList([]const u8) = .empty;
    defer words.deinit(gpa);
    for ([_][]const u8{ "one", "two", "one" }) |w| try words.append(gpa, w);
    var counts = std.StringHashMap(usize).init(gpa);
    defer counts.deinit();
    for (words.items) |w| {
        const seen = try counts.getOrPut(w);
        seen.value_ptr.* = if (seen.found_existing) seen.value_ptr.* + 1 else 1;
    }
    std.debug.print("{d} words, {d} of them different\n", .{ words.items.len, counts.count() });
}

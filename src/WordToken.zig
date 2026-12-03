/// Read plain words from a byte array. Ignore all punctuation.
pub const WordToken = @This();

start: u32,
end: u32,
data: []const u8,

pub const empty = WordToken{
    .start = 0,
    .end = 0,
    .data = "",
};

/// Wrap a string of bytes with a parser. This wrapper does
/// not need `deinit()`. Use `slice()` to fetch current word
/// and `next()` to move to next word..
pub fn init(text: []const u8) Error!WordToken {
    const token = WordToken{
        .start = 0,
        .end = if (std.mem.startsWith(u8, text, "\xEF\xBB\xBF")) 3 else 0,
        .data = text,
    };
    return token.next();
}

/// Returns `true` if calling `slice()` would return a word or
/// `false` if no more words exist to be read.
pub fn has_token(self: *const WordToken) bool {
    return self.start != self.end;
}

/// Returns 'true` if calling `next()` would find another word token.
pub fn has_next_token(self: *const WordToken) Error!bool {
    if (self.end >= self.data.len) return false;

    var current = self.end;
    var c: u21 = try self.char(&current);

    while (is_punctuation(c)) {
        if (c == 0 or self.end >= self.data.len) return false;
        c = try self.char(&current);
    }
    return true;
}

/// Read the next token from the data stream.
pub fn next(self: *const WordToken) Error!WordToken {
    if (self.end >= self.data.len) {
        return .{
            .start = self.end,
            .end = self.end,
            .data = self.data,
        };
    }

    var current = self.end;
    var start = current;
    var c: u21 = try self.char(&current);

    // Read until the first real character
    while (is_punctuation(c)) {
        if (c == 0 or self.end >= self.data.len) return .{
            .start = current,
            .end = current,
            .data = self.data,
        };
        start = current;
        c = try self.char(&current);
    }

    // Read until a proper word divider (along with any inner
    // ending punctuation.
    var end = current;
    var real_end = current;
    while (!is_word_breaking(c)) {
        if (c == 0 or self.end >= self.data.len) break;
        if (!is_punctuation(c))
            real_end = current;
        end = current;
        c = try self.char(&current);
    }

    return .{
        .start = start,
        .end = real_end,
        .data = self.data,
    };
}

/// Return true if this character cannot ever be inside a word.
inline fn is_word_breaking(c: u21) bool {
    return is_punctuation(c) and c != '\'' and c != '’';
}

inline fn is_punctuation(c: u21) bool {
    return c < '0' or (c > '9' and c < 'A') or (c > 'Z' and c < 'a') or
        (c > 'z' and c < 128) or c == '·' or c == ',' or
        c == '«' or c == '»' or c == '?' or c == '|' or
        c == '[' or c == ']' or c == '{' or c == '}' or
        c == '“' or c == '”' or c == '‘' or c == '’' or c == '~' or
        c == ':' or c == ';' or c == '!' or c == '<' or c == '>';
}

/// Read the next character from the data stream.
inline fn char(self: *const WordToken, index: *u32) Error!u21 {
    if (index.* >= self.data.len) return 0;
    const x: u8 = self.data[index.*];
    const l = @as(u32, std.unicode.utf8ByteSequenceLength(x) catch {
        std.debug.print("invalid utf8.\n", .{});
        std.debug.print("  at byte {any} in {any}\n", .{ index.*, self.data });
        std.debug.print("  {s}\n", .{self.data});
        return Error.InvalidUtf8;
    });
    const c: u21 = std.unicode.utf8Decode(self.data[index.*..(index.* + l)]) catch {
        std.debug.print("invalid utf8.\n", .{});
        std.debug.print("  at byte {any} in {any}\n", .{ index.*, self.data });
        std.debug.print("  {s}\n", .{self.data});
        return Error.InvalidUtf8;
    };
    index.* += l;
    return c;
}

/// Peek into the next character in the data stream.
inline fn peek(self: *const WordToken, index: u32) Error!u21 {
    if (index >= self.data.len) return 0;
    const x: u8 = self.data[index];
    const l = @as(u32, std.unicode.utf8ByteSequenceLength(x) catch |e| {
        std.debug.print("invalid utf8.\n", .{});
        std.debug.print("  at byte {any} in {any}\n", .{ index, self.data });
        std.debug.print("  {s}\n", .{self.data});
        return e;
    });
    const c: u21 = std.unicode.utf8Decode(self.data[index..(index + l)]) catch |e| {
        std.debug.print("invalid utf8.\n", .{});
        std.debug.print("  at byte {any} in {any}\n", .{ index, self.data });
        std.debug.print("  {s}\n", .{self.data});
        return e;
    };
    return c;
}

/// Return the slice of data backing a token.
pub inline fn slice(self: *const WordToken) []const u8 {
    return self.data[self.start..self.end];
}

pub const Error = error{
    InvalidUtf8,
};

test "tokenise_nothing" {
    try expectEqualStrings("", (try WordToken.init("")).slice());
}

test "tokenise_whitespace" {
    const token = try WordToken.init(" \n  \n ");
    try expectEqual(false, token.has_token());
    try expectEqualStrings("", token.slice());
    try expectEqualStrings("", (try token.next()).slice());
}

test "tokenise_punctuation" {
    var token = try WordToken.init("\"green book\" hello, goodbye. don't·");
    try expectEqualStrings("green", token.slice());
    try expectEqual(1, token.start);
    try expectEqual(6, token.end);

    token = try token.next();
    try expectEqualStrings("book", token.slice());

    token = try token.next();
    try expectEqualStrings("hello", token.slice());

    token = try token.next();
    try expectEqualStrings("goodbye", token.slice());

    token = try token.next();
    try expectEqualStrings("don't", token.slice());

    try expectEqual(true, token.has_token());
    try expectEqual(false, token.has_next_token());
    token = try token.next();
    try expectEqual(false, token.has_token());
    try expectEqualStrings("", token.slice());
}

test "tokenise_punctuation_2" {
    var token = try WordToken.init(" 'don't',");
    try expectEqualStrings("don't", token.slice());
    try expectEqual(2, token.start);
    try expectEqual(7, token.end);
}

test "tokenise_punctuation_3" {
    var token = try WordToken.init(" 'should'nt!', ");
    try expectEqual(true, token.has_token());
    try expectEqualStrings("should'nt", token.slice());
    try expectEqual(2, token.start);
    try expectEqual(11, token.end);
    try expectEqual(true, token.has_token());
    try expectEqual(false, token.has_next_token());
}

test "tokenise_punctuation_4" {
    var token = try WordToken.init("a\n|\nb|c");
    try expectEqualStrings("a", token.slice());
    token = try token.next();
    try expectEqualStrings("b", token.slice());
    token = try token.next();
    try expectEqualStrings("c", token.slice());
    token = try token.next();
    try expectEqualStrings("", token.slice());
}

test "tokenise_punctuation_unicode" {
    var token = try WordToken.init("This “word” is a ‘word’.  I didn’t go.");
    try expectEqualStrings("This", token.slice());
    token = try token.next();
    try expectEqualStrings("word", token.slice());
    token = try token.next();
    try expectEqualStrings("is", token.slice());
    token = try token.next();
    try expectEqualStrings("a", token.slice());
    token = try token.next();
    try expectEqualStrings("word", token.slice());
    token = try token.next();
    try expectEqualStrings("I", token.slice());
    token = try token.next();
    try expectEqualStrings("didn’t", token.slice());
    try expectEqual(true, token.has_token());
    token = try token.next();
    try expectEqualStrings("go", token.slice());
    try expectEqual(true, token.has_token());
    try expectEqual(false, token.has_next_token());
    token = try token.next();
    try expectEqual(false, token.has_token());
    try expectEqual(false, token.has_next_token());
    try expectEqualStrings("", token.slice());
}

test "tokenise_italian_quotes" {
    var token = try WordToken.init("This «θυγατρός;».  I didn’t go.");
    try expectEqualStrings("This", token.slice());
    token = try token.next();
    try expectEqualStrings("θυγατρός", token.slice());
    token = try token.next();
    try expectEqualStrings("I", token.slice());
}

const std = @import("std");
const err = std.log.err;
const eql = std.mem.eql;
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;

const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

/// Given the text of a word, make a best guess at what
/// the glosses for this word might be.
pub fn glossByText(
    dictionary: *praxis.Dictionary,
    text: []const u8,
    buffer: []u8,
    user_lang: praxis.Lang,
) ?[]const u8 {
    var wi = WordToken.init(text) catch return null;
    if (!wi.has_token()) return "-";
    const word = wi.slice();

    if (std.mem.eql(u8, "ῥώννυμι", word)) return "goodbye";

    const form = selectClosestForm(dictionary, word) orelse {
        warn("dictionary has no form {q} with glosses.", .{text});
        return null;
    };

    return generateGlossText(form, word, user_lang, buffer);
}

/// Given the text of a word, make a best guess at what
/// the glosses for this word might be.
pub fn glossByParsing(
    dictionary: *praxis.Dictionary,
    text: []const u8,
    parsing: praxis.Parsing,
    buffer: []u8,
    user_lang: praxis.Lang,
) ?[]const u8 {
    var wi = WordToken.init(text) catch return null;
    if (!wi.has_token()) return null;
    const word = wi.slice();

    if (std.mem.eql(u8, "ῥώννυμι", word)) return "goodbye";

    const form = selectClosestParsing(dictionary, word, parsing) orelse {
        warn("glossByParsing match failed. {q} {f} Falling back...", .{text, parsing});
        return glossByText(dictionary, text, buffer, user_lang);
    };

    return generateGlossText(form, word, user_lang, buffer);
}

fn selectClosestParsing(
    dictionary: *praxis.Dictionary,
    word: []const u8,
    parsing: praxis.Parsing,
) ?*praxis.Form {
    const lookup = dictionary.by_form.lookup(word) catch |e| {
        err("Error calling lookup on word {q}. {t}", .{ word, e });
        return null;
    };

    const result = lookup orelse return {
        err("gloss lookup: by_form.lookup({q}) found no results.", .{word});
        return null;
    };

    // Find an exact match with gloss data.
    for (result.exact_accented.items) |f| {
        if (parsing != f.parsing) continue;
        if (f.glosses.items.len > 0)
            return f;
    }

    // Find an exact match where the root/lexeme has gloss data.
    for (result.exact_accented.items) |f| {
        if (parsing != f.parsing) continue;
        if (f.lexeme) |lexeme| {
            if (lexeme.glosses.items.len > 0)
                return f;
        }
    }

    if (result.exact_accented.items.len > 0) {
        warn("gloss lookup: exact form {s} in dictionary without gloss.", .{word});
    } else if (result.exact_unaccented.items.len > 0) {
        warn("gloss lookup: unaccented form {s} in dictionary without gloss.", .{word});
    }
    return null;
}

fn selectClosestForm(
    dictionary: *praxis.Dictionary,
    word: []const u8,
) ?*praxis.Form {
    const lookup = dictionary.by_form.lookup(word) catch |e| {
        err("Error calling lookup on word {q}. {t}", .{ word, e });
        return null;
    };

    const result = lookup orelse return {
        err("gloss lookup: Word {s} not in dictionary.", .{word});
        return null;
    };

    // Find an exact match with gloss data.
    for (result.exact_accented.items) |f| {
        if (ignored_uncommon_forms(f.uid)) continue;
        if (f.glosses.items.len > 0)
            return f;
    }

    // Find an exact match where the root/lexeme has gloss data.
    for (result.exact_accented.items) |f| {
        if (ignored_uncommon_forms(f.uid)) continue;
        if (f.lexeme) |lexeme| {
            if (lexeme.glosses.items.len > 0)
                return f;
        }
    }

    if (result.exact_accented.items.len > 0) {
        warn("gloss lookup: exact form {s} in dictionary without gloss.", .{word});
    } else if (result.exact_unaccented.items.len > 0) {
        warn("gloss lookup: unaccented form {s} in dictionary without gloss.", .{word});
    }
    return null;
}

/// List a cleaned up set of glosses for a particular
/// `form`. Returns the first two glosses, unless the
/// `word` field matches a custom list of preferred gloss
/// counts.
pub fn generateGlossText(
    form: *praxis.Form,
    word: []const u8,
    user_lang: praxis.Lang,
    buffer: []u8,
) []const u8 {
    var w = std.Io.Writer.fixed(buffer);

    const limit = maxGlossCount(word);
    var glosses: ?*praxis.Gloss = null;

    glosses = form.glossesByLang(user_lang);
    if (glosses == null and form.lexeme != null) {
        glosses = form.lexeme.?.glossesByLang(user_lang);
    }
    if (glosses == null) {
        glosses = form.glossesByLang(.english);
    }
    if (glosses == null and form.lexeme != null) {
        glosses = form.lexeme.?.glossesByLang(.english);
    }
    if (glosses) |g| {
        for (g.glosses(), 0..) |gloss, count| {
            if (count == limit) break;
            if (w.end > 0) w.writeAll(", ") catch return w.buffered();
            w.writeAll(clean_gloss(gloss)) catch return w.buffered();
        }
    }

    if (w.end == 0) {
        err("Word {s} has no glosses. {d}", .{
            word,
            form.uid,
        });
        return "-";
    }

    w.writeByte('.') catch return w.buffered();
    return w.buffered();
}

fn clean_gloss(item: []const u8) []const u8 {
    if (std.mem.endsWith(u8, item, " {+gen}"))
        return item[0 .. item.len - 7];
    if (std.mem.endsWith(u8, item, " {+acc}"))
        return item[0 .. item.len - 7];
    if (std.mem.endsWith(u8, item, " {+dat}"))
        return item[0 .. item.len - 7];
    if (std.mem.endsWith(u8, item, " {+nom}"))
        return item[0 .. item.len - 7];
    return item;
}

/// These forms are sometimes accidentally chosen instead of
/// the more command form. Block these when auto detecting forms.
fn ignored_uncommon_forms(uid: u32) bool {
    const ignored = [_]u32{
        5351526, //"οἴκοι",
        12429140, 13981270, //"ἀνοίξει",
        //"εἰμί",
        //"αὐτός",
        //"ἄνοιξις",
        //"μέλαν",
        100798, 100799, // "οὗ",
        //"ὁ",
        //"λύσις",
        137190, 102716, // τῇ
        //"εἷς",
        10116756, //"Ἅννας",
        3793807,
        3559933,
        4160149,
        14813921,
        13886558,
    };
    for (ignored) |id| {
        if (uid == id) return true;
    }

    return false;
}

/// For beginners, the extra glosses can be confusing, some words should
/// use just the first gloss.
fn maxGlossCount(word: []const u8) u8 {
    const exceptions = [_][]const u8{
        "ἔξω",
        "ὑπό",
        "ἀλέκτωρ",
        "ἐπί",
        "εἰς",
        "ἐκ",
        "οὗτος",
        "παῖς",
        "καθίζω",
        "ὁ",
        "ἡ",
        "τό",
        "τὸ",
        "γάζα",
        "αὐτός",
        "αὐτή",
        "αὐτό",
    };
    for (exceptions) |exception|
        if (std.mem.eql(u8, exception, word)) return 1;

    return 2;
}

const std = @import("std");

const praxis = @import("praxis");
const Lang = praxis.Lang;
const engine = @import("engine");
const err = engine.log.err;
const warn = engine.log.warn;

const WordToken = @import("WordToken.zig").WordToken;

const ac = @import("App.zig");

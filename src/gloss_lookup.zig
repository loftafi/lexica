pub fn gloss_lookup(
    dictionary: *praxis.Dictionary,
    text: []const u8,
    buffer: []u8,
    user_lang: praxis.Lang,
) []const u8 {
    var wi = WordToken.init(text) catch return "-";
    if (!wi.has_token()) return "-";
    const word = wi.slice();

    var w = std.Io.Writer.fixed(buffer);
    var form: ?*praxis.Form = null;

    if (std.mem.eql(u8, "ῥώννυμι", word)) return "goodbye";

    const lookup = dictionary.by_form.lookup(word) catch |e| {
        err("Word {s} lookup failed. {t}", .{ word, e });
        return "";
    };

    if (lookup) |result| {
        for (result.exact_accented.items) |f| {
            if (ignored_uncommon_forms(f.uid)) continue;
            if (f.glosses.items.len > 0)
                form = f;
        }
        for (result.exact_accented.items) |f| {
            if (ignored_uncommon_forms(f.uid)) continue;
            if (f.lexeme) |lexeme| {
                if (lexeme.glosses.items.len > 0)
                    form = f;
            }
        }
        for (result.exact_accented.items) |f| {
            if (ignored_uncommon_forms(f.uid)) continue;
            form = f;
        }
        if (form == null) {
            for (result.exact_unaccented.items) |f| {
                if (ignored_uncommon_forms(f.uid)) continue;
                form = f;
            }
        }
    }
    if (form == null) {
        err("Word {s} not in dictionary.", .{word});
        return "";
    }

    const limit = get_gloss_limit(word);
    var glosses: ?*praxis.Gloss = null;
    if (form) |f| {
        glosses = f.glossesByLang(user_lang);
        if (glosses == null and f.lexeme != null) {
            glosses = f.lexeme.?.glossesByLang(user_lang);
        }
        if (glosses == null) {
            glosses = f.glossesByLang(.english);
        }
        if (glosses == null and f.lexeme != null) {
            glosses = f.lexeme.?.glossesByLang(.english);
        }
        if (glosses) |g| {
            for (g.glosses(), 0..) |gloss, count| {
                if (count == limit) break;
                if (w.end > 0) w.writeAll(", ") catch return w.buffered();
                w.writeAll(clean_gloss(gloss)) catch return w.buffered();
            }
        }
    }
    if (w.end == 0) {
        err("Word {s} has no glosses. {d}", .{
            word,
            if (form) |f| f.uid else 0,
        });
        return "-";
    } else {
        w.writeByte('.') catch return w.buffered();
    }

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
fn get_gloss_limit(word: []const u8) usize {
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

const WordToken = @import("WordToken.zig").WordToken;

const ac = @import("App.zig");

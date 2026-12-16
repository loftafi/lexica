/// Search the dictionary contents.
pub const SearchScreen = @This();

pub const MAX_SEARCH_RESULTS: usize = 30;

app: *App = undefined,

panel: *Entity = undefined,
scroller: *Entity = undefined,
text_input: *Entity = undefined,

reader_button: *Entity = undefined,
reader_reference: praxis.Reference = .unknown,
resource_heading: *Entity = undefined,

seen_result: AutoHashMap(u24, *Form) = undefined,
search_results: [MAX_SEARCH_RESULTS]*Entity = undefined,
search_result_form: [MAX_SEARCH_RESULTS]?*praxis.Form = @splat(null),

strings: engine.StringBucket,

pub fn show(
    self: *SearchScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    try self.app.menu_ui.displayMenus(display, entity);
    if (display.currentPanel()) |current| if (current == self.panel) return;
    try display.choosePanel(self.panel.name, event);
}

pub fn init(self: *SearchScreen, app: *App) !void {
    self.app = app;
    self.strings = .init(app.allocator);

    try app.display.requireResourceRecord("dict", .bin);

    self.seen_result = AutoHashMap(u24, *Form).init(app.display.allocator);

    _ = try app.display.appendPanel(
        \\panel:panel name "search.screen" hidden vertical choosable
        \\  layout grows grows align centre start
        \\  pad left=1em right=1em top=0.8em
        \\  minimum width=300 height=300
        \\  maximum width=450
        \\  spacing 12
        \\{
        \\  text_input name "search_query"
        \\    image_corner_radius=14 corner_radius=0.5em
        \\    layout grows shrinks
        \\    minimum height=1em
        \\    background_image "white rounded rect"
        \\    placeholder_text "αγαπη, agape, love"
        \\    icon_default "icon search"
        \\    pad 0.5em 0.5em 0.5em 0.5em
        \\    max_length 30
        \\    on_change searchQueryChanged
        \\    on_submit searchQueryChanged
        \\  panel:scroller name "search.results.scroller" vertical spacing 10
        \\    layout grows grows weight 250
        \\    align centre start
        \\    minimum width=300 height=300
        \\    scroll vertical
        \\  panel layout fixed fixed
        \\    rect width=50 height=55
        \\}
    , SearchScreen, self);

    self.reader_button = try self.initResourceButtonPanel(app.display, self.scroller);

    // Keep a global array of these for easy access to their position in the element tree.
    var x: usize = 0;
    for (0..MAX_SEARCH_RESULTS) |i| {
        const element = try self.initSearchResultPanel(app.display, self.scroller);
        self.search_results[i] = element;
        self.search_result_form[i] = null;
        if (i < app.view_history.items.len) {
            self.search_result_form[i] = app.view_history.items[i];
            try self.updateSearchResult(self.search_result_form[i].?, &x, &self.seen_result, "");
        }
    }
}

pub fn initResourceButtonPanel(
    self: *SearchScreen,
    display: *Display,
    parent: *Entity,
) engine.Error!*Entity {
    const panel = try parent.append(
        \\panel name "resource.result" horizontal hidden
        \\  aria_label "Resource Button Row" can_focus
        \\  pad left=0.5em right=0.5em top=0.5em bottom=0.5em
        \\  layout grows shrinks style faded
        \\  on_pressed tapResourceResult
        \\  image_corner_radius=14 corner_radius=0.75em
        \\  background_image "white rounded rect"
        \\{
        \\  sprite layout fixed fixed rect width=1em height=1em
        \\    background_image "icon book" fit never_focus
        \\    style tinted
        \\  panel layout grows shrinks weight 10 horizontal minimum height=1em {
        \\    label name "resource_heading" style normal never_focus
        \\      minimum width=30 height=10
        \\      text_size normal pad left=0.25em
        \\      text "Matthew 3:5" style faded
        \\  }
        \\  label name "resource_code" accessibility_focus style faded
        \\    minimum width=30 layout shrinks shrinks
        \\    text "GNT"
        \\}
    , SearchScreen, self, display);
    if (panel.getChild(1)) |p| {
        if (p.getChildByName("resource_heading")) |name_label| {
            self.resource_heading = name_label;
        }
    }
    return panel;
}

fn showReaderButtonRow(
    self: *SearchScreen,
    display: *Display,
    name: []const u8,
    code: []const u8,
) Allocator.Error!void {
    try self.reader_button.setVisibility(display, .visible);
    try self.resource_heading.setText(display, name);
    if (self.reader_button.getChildByName("resource_code")) |code_label| {
        try code_label.setText(display, code);
    }
    self.reader_button.aria_label = self.strings.addFmt("View '{s}' in '{s}'", .{
        name,
        code,
    }) catch "View Details";
}

fn hideReaderButton(
    self: *SearchScreen,
    display: *Display,
) Allocator.Error!void {
    try self.reader_button.setVisibility(display, .hidden);
}

pub fn initSearchResultPanel(
    self: *SearchScreen,
    display: *Display,
    parent: *Entity,
) engine.Error!*Entity {
    return parent.append(
        \\panel name "search.result" vertical hidden
        \\  aria_label "Search Result Row" can_focus
        \\  pad left=7
        \\  layout grows shrinks
        \\  on_pressed tapSearchResult
        \\{
        \\  panel name "top_row" never_focus horizontal spacing 10
        \\    minimum height=10 pad top=2
        \\    layout grows shrinks
        \\    align start start
        \\{
        \\  label name "word" accessibility_focus style tinted
        \\    minimum width=30 height=10 layout shrinks shrinks
        \\    text_size subheading
        \\    pad left=3 right=3
        \\  label name "transliteration" accessibility_focus style tinted
        \\    minimum width=30 layout shrinks shrinks
        \\    pad left=3 top=4
        \\}
        \\  label name "glosses" accessibility_focus layout grows shrinks
        \\    pad left=4 bottom=1 minimum width=300 height=10
        \\}
    , SearchScreen, self, display);
}

pub fn deinit(self: *SearchScreen, _: Allocator) void {
    self.seen_result.deinit();
    self.strings.deinit();
}

pub fn remove_form_from_view_history(self: *SearchScreen, form: *praxis.Form) void {
    for (0..self.app.view_history.items.len) |i| {
        if (self.app.view_history.items[i].uid == form.uid) {
            _ = self.app.view_history.orderedRemove(i);
            return;
        }
    }
}

pub fn tapSearchResult(
    self: *SearchScreen,
    display: *Display,
    element: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    for (self.search_results, 0..) |i, x| {
        if (i == element) {
            if (self.search_result_form[x]) |form| {
                self.remove_form_from_view_history(form);
                if (self.app.view_history.items.len == App.MAX_SEARCH_HISTORY) {
                    _ = self.app.view_history.pop();
                }
                try self.app.view_history.insert(display.allocator, 0, form);
                self.app.saveSearchHistory() catch {
                    err("Save word view history failed.", .{});
                };
                if (form.lexeme) |lexeme| {
                    //debug("tap on search result found matching form", .{});
                    return self.app.word_info.show(display, lexeme, event);
                }
                warn("tap on search result {d} has form with no lexeme", .{x});
                return;
            } else {
                warn("tap on search result {d} with no form", .{x});
                return;
            }
        }
    }
    warn("tap on search result found no form", .{});
    return;
}

pub fn tapResourceResult(
    self: *SearchScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    self.app.preference.recent_reference = self.reader_reference;
    self.app.preference.save() catch {};
    try self.app.bible_reader_screen.setup(self.app.default_bible, &self.reader_reference, .search);
    try self.app.bible_reader_screen.show(display, entity, event);
    return;
}

/// When the search query text input box
/// changes, update the search results entities.
pub fn searchQueryChanged(
    self: *SearchScreen,
    display: *Display,
    entity: *Entity,
    _: *const Event,
) error{OutOfMemory}!void {
    var query = entity.type.text_input.text.items;
    while (query.len > 0) : (query.len -= 1) {
        const c = query[query.len - 1];
        if (c != 13 and c != 10) break;
    }

    trace("search query text_input changed: {q}", .{query});

    // Clear old search results
    for (0..MAX_SEARCH_RESULTS) |i| {
        const top = self.search_results[i].type.panel.children.items[0];
        try top.type.panel.children.items[0].setText(display, "");
        try top.type.panel.children.items[1].setText(display, "");
        try self.search_results[i].type.panel.children.items[1].setText(display, "");
        self.search_results[i].visible = .hidden;
        self.search_result_form[i] = null;
    }
    try self.resource_heading.setText(display, "");
    self.strings.deinit();
    self.strings = .init(self.app.allocator);

    // Reader module search
    try self.hideReaderButton(display);
    if (query.len > 0) {
        if (praxis.Reference.parse(query)) |reference| {
            if (reference.chapter != 0) {
                if (self.app.default_bible.exists(reference)) {
                    const n = self.strings.addFmt("{s} {d}", .{
                        reference.book.info().english,
                        reference.chapter,
                    }) catch "";
                    if (n.len > 0) {
                        try self.showReaderButtonRow(display, n, "GNT");
                        self.reader_reference = reference;
                    }
                } else {
                    debug("Not a valid bible reference: {f}", .{ reference.formatLang(.english)});
                }
            }
        } else |_| {}
    }

    // Dictionary module search
    var i: usize = 0;
    self.seen_result.clearRetainingCapacity();

    const keyword = extractKeyword(query);

    var item = self.app.dictionary.by_form.lookup(keyword) catch null;
    if (item) |result| {
        var iter = result.iterator();
        while (iter.next()) |*word| {
            if (i >= MAX_SEARCH_RESULTS) {
                break;
            }
            const selected = selectPrimaryForm(word.*, keyword);
            try self.updateSearchResult(selected, &i, &self.seen_result, keyword);
        }
    }

    item = self.app.dictionary.by_gloss.lookup(keyword) catch null;
    if (item) |result| {
        var iter = result.iterator();
        while (iter.next()) |*word| {
            if (i >= MAX_SEARCH_RESULTS) {
                break;
            }
            const selected = selectPrimaryForm(word.*, keyword);
            try self.updateSearchResult(selected, &i, &self.seen_result, keyword);
        }
    }

    item = self.app.dictionary.by_transliteration.lookup(keyword) catch null;
    if (item) |result| {
        var iter = result.iterator();
        while (iter.next()) |*word| {
            if (i >= MAX_SEARCH_RESULTS) {
                break;
            }
            const selected = selectPrimaryForm(word.*, keyword);
            try self.updateSearchResult(selected, &i, &self.seen_result, keyword);
        }
    }

    trace("search for '{s}' found {d} result(s)", .{ keyword, i });

    if (i == 0 and keyword.len == 0) {
        for (self.app.view_history.items) |form| {
            self.search_result_form[i] = form;
            try self.updateSearchResult(form, &i, &self.seen_result, keyword);
        }
    }

    self.scroller.offset = .{ .x = 0, .y = 0 };

    display.need_relayout = true;
}

fn extractKeyword(text: []const u8) []const u8 {
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        const c = text[i];
        if (c < 'A' or (c > 'Z' and c < 'a')) continue;
        break;
    }
    if (i == text.len) return "";
    const start = i;
    while (i < text.len) : (i += 1) {
        const c = text[i];
        if (c < 'A' or (c > 'Z' and c < 'a')) break;
    }
    return text[start..i];
}

test extractKeyword {
    try std.testing.expectEqualStrings("abc", extractKeyword("'abc' def"));
    try std.testing.expectEqualStrings("abc", extractKeyword("abc, def"));
    try std.testing.expectEqualStrings("abc", extractKeyword("--  `abc`, def"));
}

/// Initial setup with recently viewed word history.
pub fn setup(self: *SearchScreen, display: *Display) error{OutOfMemory}!void {
    var x: usize = 0;
    for (0..MAX_SEARCH_RESULTS) |i| {
        if (i < self.app.view_history.items.len) {
            self.search_result_form[i] = self.app.view_history.items[i];
            try self.updateSearchResult(self.search_result_form[i].?, &x, &self.seen_result, "");
        } else {
            const top = self.search_results[i].type.panel.children.items[0];
            try top.type.panel.children.items[0].setText(display, "");
            try top.type.panel.children.items[1].setText(display, "");
            try self.search_results[i].type.panel.children.items[1].setText(display, "");
            self.search_results[i].visible = .hidden;
            self.search_result_form[i] = null;
        }
    }
}

/// Update the contents of a search result row.
inline fn updateSearchResult(
    self: *SearchScreen,
    form: *praxis.Form,
    i: *usize,
    seen: *AutoHashMap(u24, *Form),
    _: []const u8,
) Allocator.Error!void {
    var search_result = self.search_results[i.*];
    const display = self.app.display;

    if (form.lexeme) |lexeme| {
        if (seen.contains(lexeme.uid)) {
            return;
        }
        try seen.put(lexeme.uid, form);
    }

    var buffer: [500]u8 = undefined;
    var glosses = std.Io.Writer.fixed(&buffer);
    if (form.glossesByLang(Lang.english)) |value| {
        value.string(&glosses) catch return;
    } else {
        return;
    }

    var transliteration: [praxis.max_word_size * 2]u8 = undefined;
    const transliterated = praxis.transliterateSyllables(form.word, true, "·", &transliteration) catch "";

    search_result.aria_label = self.strings.addFmt("View '{s}' details", .{form.word}) catch "View Details";

    const top = search_result.type.panel.children.items[0];
    const bottom = search_result.type.panel.children.items[1];
    try top.type.panel.children.items[0].setText(display, form.word);
    try top.type.panel.children.items[1].setText(display, try self.strings.add(transliterated));
    try bottom.setText(display, try self.strings.add(glosses.buffered()));
    search_result.visible = .visible;
    self.search_result_form[i.*] = form;
    i.* += 1;
}

/// If the query text matches the root/primary lexeme form, use the
/// root/primary lexeme form instead of the search result form.
pub fn selectPrimaryForm(word: *praxis.Form, query: []const u8) *Form {
    if (word.lexeme == null) {
        return word;
    }
    const primary = word.lexeme.?.primaryForm();
    if (primary == null) {
        return word;
    }

    // Check prefix presuming Greek letters
    var normalised: praxis.Normaliser.Keywords(praxis.max_word_size + 1) = .empty;
    const k = normalised.normalise(primary.?.word) catch |e| {
        warn("selectPrimaryForm({s},{s}) normalise failed. {any}", .{ word.word, query, e });
        return word;
    };
    if (std.mem.startsWith(u8, k.unaccented, query)) {
        return primary.?;
    }
    if (std.mem.startsWith(u8, k.accented, query)) {
        return primary.?;
    }

    // Check prefix presuming transliterated English
    var buffer: [praxis.max_word_size * 2]u8 = undefined;
    const transliterated = praxis.transliterateSyllables(primary.?.word, false, "·", &buffer) catch |e| {
        warn("selectPrimaryForm({s},{s}) transliterate failed {any}", .{ word.word, query, e });
        return word;
    };
    if (std.ascii.startsWithIgnoreCase(transliterated, query)) {
        return primary.?;
    }

    return word;
}

const std = @import("std");
const Allocator = std.mem.Allocator;
const AutoHashMap = std.AutoHashMap;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const debug = engine.log.debug;
const trace = engine.log.trace;
const info = engine.log.info;
const warn = engine.log.warn;
const err = engine.log.err;

const praxis = @import("praxis");
const Lang = praxis.Lang;
const Form = praxis.Form;

const App = @import("App.zig");
const MenuUI = @import("MenuUI.zig");
const WordInfoScreen = @import("WordInfoScreen.zig");
const show_word_panel = WordInfoScreen.show;

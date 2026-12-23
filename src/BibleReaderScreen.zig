/// Scroll through the biblical text
pub const BibleReaderScreen = @This();

app: *App = undefined,
panel: *Entity = undefined,
back_button: *Entity = undefined,

view: View = undefined,
view2: View = undefined,
divider: *Entity = undefined,

popup: Popover = undefined,

return_screen: ReturnScreen,

pub const ReturnScreen = enum { search, library };

pub fn show(
    self: *BibleReaderScreen,
    display: *Display,
    _: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    info("choosing {s} screen: {t} ", .{ self.panel.name, self.panel.visible });
    if (display.currentPanel()) |current| if (current == self.panel) return;
    try display.choosePanel(self.panel.name, event);
    if (display.root.getChildByName("menu")) |child| {
        child.visible = .hidden;
    }
}

/// Setup the primary view with a requested module and reference.
pub fn setup(
    self: *BibleReaderScreen,
    module: *Module,
    reference: *const Reference,
    return_screen: ReturnScreen,
) Allocator.Error!void {
    self.view.module = module;
    self.view2.module = module;
    self.return_screen = return_screen;

    self.view.set(self.app.allocator, self.app.display, module, reference) catch |e| {
        err("Setup BibleReader panel with reference failed. {t}", .{e});
        return;
    };

    self.view2.set(self.app.allocator, self.app.display, module, reference) catch |e| {
        err("Setup BibleReader panel with reference failed. {t}", .{e});
        return;
    };

    notice("reader has {d} words to hover", .{self.view.words.count()});
}

pub fn init(self: *BibleReaderScreen, app: *App) !void {
    self.app = app;

    try app.display.requireResourceRecord("dict", .bin);

    _ = try app.display.appendPanel(
        \\panel:panel name "bible.screen" choosable
        \\  hidden vertical
        \\  layout grows grows align centre centre
        \\  on_visibility displayBackButton
        \\  on_resized resizePanel
        \\{
        \\  panel name "menubar" horizontal
        \\    layout grows shrinks align centre centre {
        \\    label name "title" weight 10
        \\      layout grows shrinks align centre centre
        \\      text_size small style faded
        \\      pad left=2em right=2em top=0.8em bottom=0.8em
        \\      on_pressed tapResourcePicker1
        \\    button name "button" weight 2
        \\      layout grows shrinks align centre centre
        \\      style tinted
        \\      pad left=0.1em right=0.6em top=0.8em bottom=0.8em
        \\      icon_size width=1em height=1em
        \\      icon_default "icon-split"
        \\      icon_hover "icon-split"
        \\      icon_pressed "icon-split"
        \\      on_pressed tapSplitScreen
        \\  }
        \\  text_area name "scroller" visible
        \\    layout grows grows weight 10
        \\    scroll vertical align start start
        \\    pad left=1em right=1em minimum height=7em
        \\    text "." line_spacing 4
        \\    on_element_event onTextEvent on_ui_event onUiEvent
        \\  panel:divider name "divider"
        \\    layout fixed fixed rect width=1em height=1em
        \\  panel name "menubar2" horizontal
        \\    layout grows shrinks align centre centre {
        \\    label name "title2" weight 10
        \\      layout grows shrinks align centre centre
        \\      text_size small style faded
        \\      pad left=2em right=2em top=0.1em bottom=0.4em
        \\      on_pressed tapResourcePicker2
        \\    button name "button" weight 2 hidden
        \\      layout grows shrinks align centre centre
        \\      pad left=0.1em right=0.6em top=0.1em bottom=0.8em
        \\      style tinted
        \\      icon_size width=1em height=1em
        \\      icon_default "icon-split"
        \\      icon_hover "icon-split"
        \\      icon_pressed "icon-split"
        \\  }
        \\  text_area name "scroller2" visible
        \\    layout grows grows weight 10
        \\    scroll vertical align start start
        \\    pad left=1em right=1em minimum height=7em
        \\    text "." line_spacing 4
        \\    on_element_event onTextEvent on_ui_event onUiEvent
        \\}
    , BibleReaderScreen, self);

    _ = try self.panel.append(
        \\button:back_button name "back" can_focus
        \\    rect x=0 y=0 width=55 height=55
        \\    layout fixed fixed float
        \\    pad left=10 right=10 top=10 bottom=10
        \\    icon_size width=35 height=35
        \\    icon_default "icon-back"
        \\    icon_pressed "icon-back"
        \\    icon_hover "icon-back"
        \\    on_pressed tapBack
    , BibleReaderScreen, self, app.display);

    var menubar = self.panel.getChildByName("menubar") orelse unreachable;
    self.view = try .init(
        app.allocator,
        menubar,
        menubar.getChildByName("title") orelse unreachable,
        self.panel.getChildByName("scroller") orelse unreachable,
    );

    menubar = self.panel.getChildByName("menubar2") orelse unreachable;
    self.view2 = try .init(
        app.allocator,
        menubar,
        menubar.getChildByName("title2") orelse unreachable,
        self.panel.getChildByName("scroller2") orelse unreachable,
    );

    try self.popup.init(self.panel, app.display, app);
}

pub fn deinit(self: *BibleReaderScreen) void {
    self.view.deinit();
    self.view2.deinit();
    self.* = undefined;
}

pub fn displayBackButton(self: *BibleReaderScreen, display: *Display, _: *Entity) Allocator.Error!void {
    self.back_button.rect.x = display.safe_area.left;
    self.back_button.rect.y = display.safe_area.top;
}

pub fn resizePanel(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
) bool {
    self.displayBackButton(display, entity) catch {};
    return false;
}

pub fn tapBack(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    switch (self.return_screen) {
        .search => try self.app.search_screen.show(display, entity, event),
        .library => try self.app.library.show(display, entity, event),
    }
}

pub fn tapResourcePicker1(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    debug("resource picker 1", .{});
    if (self.view.module) |module| {
        self.app.book_picker_overlay.setup(module) catch |e| {
            debug("resource picker initialisation failed. {t}", .{e});
            return;
        };
        try self.app.book_picker_overlay.show(display, entity, event);
    }
}

pub fn tapResourcePicker2(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    debug("resource picker 2", .{});
    if (self.view2.module) |module| {
        self.app.book_picker_overlay.setup(module) catch |e| {
            debug("resource picker initialisation failed. {t}", .{e});
            return;
        };
        try self.app.book_picker_overlay.show(display, entity, event);
    }
}

pub fn tapSplitScreen(
    self: *BibleReaderScreen,
    display: *Display,
    _: *Entity,
    _: *const Event,
) error{OutOfMemory}!void {
    if (self.view2.scroller.visible == .visible) {
        try self.view2.menubar.setVisibility(display, .hidden);
        try self.view2.scroller.setVisibility(display, .hidden);
    } else {
        try self.view2.menubar.setVisibility(display, .visible);
        try self.view2.scroller.setVisibility(display, .visible);
    }
    //self.panel.recalculateChildWeights();
}

pub fn onTextEvent(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
    word: *const Entity.TextElement,
) Allocator.Error!void {
    switch (event.type) {
        .mouse_enter, .mouse_down => try self.popup.show(display, entity, event, word),
        .mouse_exit, .mouse_up => try self.popup.hide(display, entity, event, word),
        .key_up, .key_down => {},
        .scroll_start, .scroll_update, .scroll_end => {},
        .unknown => {},
    }
}

pub fn onUIEvent(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) Allocator.Error!void {
    switch (event.type) {
        .scroll_update => {
            if (self.popup.current_word) |w| {
                self.popup.scroll(display, entity, event, w);
            }
        },
        .scroll_end => {
            self.popup.current_word = null;
        },
        else => {},
    }
}

pub const View = struct {
    module: ?*Module,
    reference: praxis.Reference,
    passage: std.Io.Writer.Allocating,
    words: praxis.Pool(modules.Module.Word, 5000),
    menubar: *Entity,
    title: *Entity,
    scroller: *Entity,
    title_buffer: [500]u8,

    pub fn init(
        gpa: Allocator,
        menubar: *Entity,
        title: *Entity,
        scroller: *Entity,
    ) Allocator.Error!View {
        return .{
            .module = null,
            .reference = .unknown,
            .passage = .init(gpa),
            .words = try .init(gpa),
            .menubar = menubar,
            .title = title,
            .scroller = scroller,
            .title_buffer = undefined,
        };
    }

    pub fn deinit(view: *View) void {
        view.words.deinit();
        view.passage.deinit();
        view.* = undefined;
    }

    /// Allocate and fill a string with the bbcode formatted string
    /// representation of a passage in `self.reference`.
    fn set(
        view: *View,
        gpa: Allocator,
        display: *Display,
        module: *Module,
        reference: *const Reference,
    ) (std.Io.Writer.Error || Allocator.Error)!void {
        view.module = module;
        view.reference = reference.*;
        view.passage.clearRetainingCapacity();
        view.words.deinit();
        view.words = try .init(gpa);
        view.scroller.offset = .{ .x = 0, .y = 0 };

        const title = std.fmt.bufPrint(&view.title_buffer, "{s} {d}  -  {s}", .{
            reference.book.info().english,
            reference.chapter,
            module.module.info().name,
        }) catch "";
        try view.title.setText(display, title);

        var paragraph: ?u32 = null;
        for (view.module.?.search(reference.*)) |verse| {
            if (paragraph == null or verse.paragraph != paragraph.?) {
                paragraph = verse.paragraph;
                const p = module.paragraphs[verse.paragraph];
                var v: usize = 0;
                if (view.passage.writer.end > 0)
                    try view.passage.writer.writeAll("\n\n");

                for (p.words) |word| {
                    if (v < p.verses.len and p.verses[v].index + 1 == word.text_start) {
                        try view.passage.writer.print("[sup][tinted]{d}[/tinted][/sup] ", .{
                            p.verses[v].reference.verse,
                        });
                        v += 1;
                    }
                    try appendEscaped(&view.passage.writer, word.text(p.text));
                    try view.passage.writer.writeByte(' ');
                    const i = try view.words.alloc();
                    i.* = word;
                }
            }
        }
        if (paragraph == null) {
            debug("getPassageText for '{f}' in {t} returned no data.", .{
                reference.formatLang(.english),
                module.module,
            });
        }

        try view.scroller.setText(display, view.passage.written());
        var i = view.words.iterator();
        for (view.scroller.type.text_area.paragraphs.items) |*pg| {
            for (pg.elements.items) |*word| {
                if (word.attribute.superscript) continue;
                if (i.next()) |value| {
                    //notice("next: {d}-{d} {f}", .{
                    //    value.text_start,
                    //    value.text_end,
                    //    value.parsing.extendedFormat(),
                    //});
                    word.data = value;
                } else {
                    word.data = null;
                }
                //if (!std.mem.eql(u8, word.text, self.words.items[i].text(pg.data))) {
                //    warn("mouseovers out of sync: {s} {s}", .{
                //        word.text, self.words.items[i],
                //    });
                //}
            }
        }
    }
};

fn appendEscaped(out: *Writer, value: []const u8) std.Io.Writer.Error!void {
    for (value) |c| {
        if (c == '[' or c == '{') {
            try out.writeAll("[i]");
            continue;
        }
        if (c == ']' or c == '}') {
            try out.writeAll("[/i]");
            continue;
        }
        try out.writeByte(c);
    }
}

pub const Popover = struct {
    const hint_width = 250;
    const hint_pad = 11;

    app: *App,
    gloss_buffer: [1024]u8,
    parsing_buffer: [1024]u8,

    panel: *Entity,
    heading: *Entity,
    parsing: *Entity,
    content: *Entity,
    current_word: ?*const Entity.TextElement = null,

    pub fn init(
        self: *Popover,
        parent: *Entity,
        display: *Display,
        app: *App,
    ) engine.Error!void {
        self.app = app;
        self.current_word = null;

        self.panel = try parent.add(.{
            .name = "word.hint",
            .background = .{
                .image_name = "white rounded rect",
                .corner_radius = 14,
                .image_corner_radius = 14,
            },
            .style = .emphasised,
            .visible = .hidden,
            .layout = .{ .x = .shrinks, .y = .shrinks, .position = .float },
            .pad = .{ .top = hint_pad, .bottom = hint_pad, .left = hint_pad, .right = hint_pad },
            .minimum = .{ .width = hint_width + (hint_pad * 2), .height = 40 },
            .rect = .{ .width = hint_width + (hint_pad * 2), .height = 20 },
            .type = .{ .panel = .{ .spacing = 2, .direction = .vertical } },
        }, display);
        self.heading = try self.panel.add(.{
            .name = "word",
            .style = .emphasised,
            .minimum = .{ .width = hint_width, .height = hint_pad },
            .rect = .{ .width = hint_width, .height = hint_pad },
            .layout = .{ .x = .shrinks, .y = .shrinks },
            .pad = .{ .bottom = 2 },
            .type = .{
                .label = .{ .text = "Word" },
            },
        }, display);
        self.parsing = try self.panel.add(.{
            .name = "parsing",
            .style = .emphasised,
            .minimum = .{ .width = hint_width, .height = hint_pad },
            .rect = .{ .width = hint_width, .height = hint_pad },
            .layout = .{ .x = .shrinks, .y = .shrinks },
            .pad = .{ .bottom = 2 },
            .type = .{ .label = .{ .text_size = .small } },
        }, display);
        self.content = try self.panel.add(.{
            .name = "glosses",
            .layout = .{ .x = .shrinks, .y = .shrinks },
            .style = .emphasised,
            .minimum = .{ .width = hint_width, .height = hint_pad },
            .rect = .{ .width = hint_width, .height = hint_pad },
            .pad = .{ .top = 2 },
            .type = .{
                .label = .{ .text = "gloss" },
            },
        }, display);
    }

    fn show(
        self: *Popover,
        display: *Display,
        entity: *Entity,
        event: *const Event,
        word: *const Entity.TextElement,
    ) Allocator.Error!void {
        var parsing: praxis.Parsing = .default;
        var key: []const u8 = word.text;

        if (word.attribute.superscript) {
            self.current_word = null;
            return;
        }

        self.current_word = word;

        if (word.data) |data| {
            const i: *modules.Module.Word = @ptrCast(@alignCast(data));
            const f = std.mem.print(&self.parsing_buffer, "{f}", .{i.parsing.extendedFormat()}) catch "";
            try self.parsing.setText(display, "");
            try self.parsing.setText(display, f);
            if (f.len > 0) {
                try self.parsing.setVisibility(display, .visible);
            } else {
                try self.parsing.setVisibility(display, .hidden);
            }
            parsing = i.parsing;
            if (i.word_start > i.text_start) {
                const inset = i.word_start - i.text_start;
                key = key[inset..];
            }
            if (i.word_end < i.text_end) {
                key.len -= i.text_end - i.word_end;
            }
        } else {
            try self.parsing.setText(display, "");
            try self.parsing.setVisibility(display, .hidden);
        }

        const gloss = if (parsing == praxis.Parsing.default)
            glossByText(
                self.app.dictionary,
                key,
                &self.gloss_buffer,
                .english, //self.app.preference.lang orelse .english,
            )
        else
            glossByParsing(
                self.app.dictionary,
                key,
                parsing,
                &self.gloss_buffer,
                .english, //self.app.preference.lang orelse .english,
            );

        //notice("start word hover {s}", .{word.text});
        try self.heading.setText(display, key);
        try self.panel.setVisibility(display, .visible);

        if (gloss) |value| {
            try self.content.setText(display, value);
            try self.content.setVisibility(display, .visible);
        } else {
            try self.content.setText(display, "");
            try self.content.setVisibility(display, .hidden);
            err("No gloss info for {q}", .{key});
            return;
        }

        display.need_relayout = true;
        display.relayout();
        _ = self.panel.type.panel.layout(display, self.panel);

        self.scroll(display, entity, event, word);
    }

    fn scroll(
        self: *Popover,
        display: *Display,
        entity: *Entity,
        _: *const Event,
        word: *const Entity.TextElement,
    ) void {
        const max_x_anchor = display.root.rect.width - 11 - (self.panel.rect.width);
        const x_anchor = entity.rect.x + entity.offset.x + entity.pad.left + word.location.x + (word.location.width / 2) - (self.panel.rect.width / 2);
        self.panel.rect.x = @round(engine.clamp(11, x_anchor, max_x_anchor));

        const max_y_anchor = display.root.rect.height - 11 - self.panel.rect.height;
        var y_anchor = entity.rect.y + entity.offset.y + word.location.y - self.panel.rect.height - 5;
        if (y_anchor < 11) {
            y_anchor = entity.rect.y + entity.offset.y + word.location.y + word.location.height + 5;
        }
        self.panel.rect.y = @round(engine.clamp(11, y_anchor, max_y_anchor));

        display.need_relayout = true;
        display.relayout();
    }

    fn hide(
        self: *Popover,
        display: *Display,
        _: *Entity,
        _: *const Event,
        _: *const Entity.TextElement,
    ) Allocator.Error!void {
        //notice("end word hover {s}", .{word.text});
        self.current_word = null;
        try self.parsing.setVisibility(display, .hidden);
        try self.panel.setVisibility(display, .hidden);
    }
};

const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const Writer = std.Io.Writer;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const debug = engine.log.debug;
const info = engine.log.info;
const notice = engine.log.notice;
const warn = engine.log.warn;
const err = engine.log.err;

const praxis = @import("praxis");
const Lang = praxis.Lang;
const Form = praxis.Form;
const Reference = praxis.Reference;
const Dictionary = praxis.Dictionary;

const modules = @import("modules");
const Module = modules.Module;

const App = @import("App.zig");

const glossByText = @import("gloss_lookup.zig").glossByText;
const glossByParsing = @import("gloss_lookup.zig").glossByParsing;

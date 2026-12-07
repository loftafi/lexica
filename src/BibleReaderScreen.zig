/// Scroll through the biblical text
pub const BibleReaderScreen = @This();

app: *App = undefined,
panel: *Entity = undefined,
title: *Entity = undefined,
subtitle: *Entity = undefined,
scroller: *Entity = undefined,
back_button: *Entity = undefined,
reference: praxis.Reference = .unknown,
module: ?*Module = undefined,
passage: ?[]const u8 = null,
words: praxis.Pool(modules.Module.Word, 5000),

popup: Popover = undefined,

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

/// Allocate and fill a string with the bbcode formatted string
/// representation of a passage in `self.reference`.
fn getPassageText(
    self: *BibleReaderScreen,
    gpa: Allocator,
) (std.Io.Writer.Error || Allocator.Error)![]const u8 {
    self.words.deinit();
    self.words = try .init(gpa);

    var out = std.Io.Writer.Allocating.init(gpa);
    errdefer out.deinit();
    if (self.module == null) {
        std.debug.assert(self.module == null);
        // Safety check. This should not be possible.
        return try out.toOwnedSlice();
    }

    var paragraph: ?u32 = null;
    for (self.module.?.search(self.reference)) |verse| {
        if (paragraph == null or verse.paragraph != paragraph.?) {
            paragraph = verse.paragraph;
            const p = self.module.?.paragraphs[verse.paragraph];
            var v: usize = 0;
            if (out.writer.end > 0)
                try out.writer.writeAll("\n\n");

            for (p.words) |word| {
                if (v < p.verses.len and p.verses[v].index + 1 == word.text_start) {
                    try out.writer.print("[sup][tinted]{d}[/tinted][/sup] ", .{
                        p.verses[v].reference.verse,
                    });
                    v += 1;
                }
                try out.writer.print("{s} ", .{word.text(p.text)});
                const i = try self.words.alloc();
                i.* = word;
            }
        }
    }
    if (paragraph == null) {
        debug("getPassageText for '{f}' in {t} returned no data.", .{
            self.reference.formatLang(.english),
            self.module.?.module,
        });
    }
    return try out.toOwnedSlice();
}

pub fn setup(
    self: *BibleReaderScreen,
    module: *Module,
    reference: *Reference,
) Allocator.Error!void {
    self.reference = reference.*;
    self.module = module;
    var reader_name: [500]u8 = undefined;
    const n = std.fmt.bufPrint(&reader_name, "{s} {d}", .{
        reference.book.info().english,
        reference.chapter,
    }) catch "";

    if (self.passage) |p| {
        self.app.allocator.free(p);
        self.passage = null;
    }
    self.passage = self.getPassageText(self.app.allocator) catch |e| {
        err("Setup BibleReader panel with reference failed. {t}", .{e});
        return;
    };
    self.scroller.offset = .{ .x = 0, .y = 0 };

    try self.title.setText(self.app.display, self.app.bucket.add(n) catch "");
    try self.subtitle.setText(self.app.display, module.module.info().name);
    if (self.passage) |text| {
        try self.scroller.setText(self.app.display, text);
    }

    var i = self.words.iterator();
    for (self.scroller.type.text_area.paragraphs.items) |*paragraph| {
        for (paragraph.elements.items) |*word| {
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
            //if (!std.mem.eql(u8, word.text, self.words.items[i].text(paragraph.data))) {
            //    warn("mouseovers out of sync: {s} {s}", .{
            //        word.text, self.words.items[i],
            //    });
            //}
        }
    }
    notice("reader has {d} words to hover", .{self.words.count()});
}

pub fn init(self: *BibleReaderScreen, app: *App) !void {
    self.app = app;
    self.passage = null;
    self.words = try .init(app.allocator);

    try app.display.requireResourceRecord("dict", .bin);

    _ = try app.display.appendPanel(
        \\panel:panel name "bible.screen" choosable
        \\  hidden vertical
        \\  layout grows grows align centre centre
        \\  on_visibility displayBackButton
        \\  on_resized resizePanel
        \\{
        \\  label:title text "label"
        \\    layout grows shrinks align centre centre
        \\    text_size subheading style faded
        \\    pad left=2em right=2em top=0.5em bottom=0.1em
        \\  label:subtitle text "label" style faded
        \\    layout grows shrinks align centre centre
        \\    pad left=2em right=2em bottom=0.7em
        \\  text_area:scroller layout grows grows weight 10
        \\    scroll vertical align start start
        \\    pad left=1em right=1em minimum height=7em
        \\    line_spacing 4
        \\    text "." on_element_event onEvent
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

    try self.popup.init(self.panel, app.display, app);
}

pub fn deinit(self: *BibleReaderScreen) void {
    if (self.passage != null) self.app.allocator.free(self.passage.?);
    self.words.deinit();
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
    try self.app.search_screen.show(display, entity, event);
}

pub fn onEvent(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
    word: *const Entity.TextElement,
) Allocator.Error!void {
    //debug("hover {t} {s} {t} {any}", .{ event.type, word.text, word.style, word.attribute });
    //if (word.data) |data| {
    //    const i: *modules.Module.Word = @ptrCast(@alignCast(data));
    //    debug("hovered: {f} ({any})", .{ i.parsing.extendedFormat(), i.parsing });
    //}
    switch (event.type) {
        .mouse_enter, .mouse_down => try self.popup.show(display, entity, event, word),
        .mouse_exit, .mouse_up => try self.popup.hide(display, entity, event, word),
        .key_up, .key_down => {},
        .unknown => {},
    }
}

pub const Popover = struct {
    const hint_width = 220;
    const hint_pad = 11;

    app: *App,
    gloss_buffer: [1024]u8,
    parsing_buffer: [1024]u8,

    panel: *Entity,
    heading: *Entity,
    parsing: *Entity,
    content: *Entity,

    pub fn init(
        self: *Popover,
        parent: *Entity,
        display: *Display,
        app: *App,
    ) engine.Error!void {
        self.app = app;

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
        _: *const Event,
        word: *const Entity.TextElement,
    ) Allocator.Error!void {
        const gloss = gloss_lookup(
            self.app.dictionary,
            word.text,
            &self.gloss_buffer,
            .english,
            //self.app.preference.lang orelse .english,
        );
        if (gloss.len == 0) return;

        if (word.data) |data| {
            const i: *modules.Module.Word = @ptrCast(@alignCast(data));
            const f = std.mem.print(&self.parsing_buffer, "{f}", .{i.parsing.extendedFormat()}) catch "";
            try self.parsing.setText(display, "");
            try self.parsing.setText(display, f);
            try self.parsing.setVisibility(display, .visible);
        } else {
            try self.parsing.setText(display, "");
            try self.parsing.setVisibility(display, .hidden);
        }

        //notice("start word hover {s}", .{word.text});
        try self.heading.setText(display, word.text);
        try self.content.setText(display, gloss);
        try self.panel.setVisibility(display, .visible);
        display.need_relayout = true;
        display.relayout();
        _ = self.panel.type.panel.layout(display, self.panel);
        const x_anchor = entity.rect.x + entity.offset.x + entity.pad.left + word.location.x + (word.location.width / 2) - (self.panel.rect.width / 2);
        const max_x_anchor = display.root.rect.width - 11 - (self.panel.rect.width);
        const y_anchor = word.location.y - self.panel.rect.height + entity.rect.y - 5 + entity.offset.y;

        self.panel.rect.x = @round(engine.clamp(11, x_anchor, max_x_anchor));
        self.panel.rect.y = @round(y_anchor);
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
        try self.parsing.setVisibility(display, .hidden);
        try self.panel.setVisibility(display, .hidden);
    }
};

const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;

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

const gloss_lookup = @import("gloss_lookup.zig").gloss_lookup;

/// Scroll through the biblical text
pub const BibleReaderScreen = @This();

app: *App = undefined,
panel: *Entity = undefined,
title: *Entity = undefined,
subtitle: *Entity = undefined,
scroller: *Entity = undefined,
back_button: *Entity = undefined,
reference: praxis.Reference = .unknown,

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

pub fn setup(self: *BibleReaderScreen, reference: praxis.Reference, code:[]const u8) Allocator.Error!void {
    self.reference = reference;
    var reader_name:[500]u8 = undefined;
    const n = std.fmt.bufPrint(&reader_name, "{s} {d}", .{
        reference.book.info().english,
        reference.chapter,
    }) catch "";
    try self.title.setText(self.app.display, self.app.bucket.add(n) catch "");
    try self.subtitle.setText(self.app.display, code);
    try self.subtitle.setText(self.app.display, code);
    try self.scroller.setText(self.app.display, "This is a test of a line.\n\nHere is another line of text.\n");

}

pub fn init(self: *BibleReaderScreen, app: *App) !void {
    self.app = app;

    try app.display.requireResourceRecord("dict", .bin);

    _ = try app.display.appendPanel(
        \\panel:panel name "bible.screen" choosable
        \\  hidden vertical
        \\  layout grows grows align centre centre
        \\  spacing 0
        \\  on_visibility displayBackButton
        \\  on_resized resizePanel
        \\{
        \\  label:title text "label"
        \\    layout grows shrinks align centre centre
        \\    text_size subheading style tinted
        \\    pad left=2em right=2em top=0.5em bottom=0.1em
        \\  label:subtitle text "label" style tinted
        \\    layout grows shrinks align centre centre
        \\    pad left=2em right=2em bottom=0.7em
        \\  text_area:scroller layout grows grows weight 10
        \\    scroll vertical align start start
        \\    pad left=1em right=1em minimum height=7em
        \\    text "" on_element_event wordHover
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
}

pub fn deinit(self: *BibleReaderScreen) void {
    _ = self;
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

pub fn wordHover(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
    word: *const Entity.TextElement,
) Allocator.Error!void {
    _ = self;
    _ = display;
    _ = entity;
    info("hover {t} {s}", .{ event.type, word.text });
}

const std = @import("std");
const Allocator = std.mem.Allocator;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const info = engine.log.info;

const praxis = @import("praxis");
const Lang = praxis.Lang;
const Form = praxis.Form;

const App = @import("App.zig");

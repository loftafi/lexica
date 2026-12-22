pub const BookPickerOverlay = @This();

app: *App = undefined,
panel: *Entity = undefined,
scroller: *Entity = undefined,
info2: *Entity = undefined,
new_list_button: *Entity = undefined,
bottom_spacer: *Entity = undefined,

module: *modules.Module,
name: *Entity = undefined,
ot: *Entity = undefined,
nt: *Entity = undefined,
title: *Entity = undefined,
chapter: *Entity = undefined,

chosen_book: Book = undefined,

pub fn init(
    self: *BookPickerOverlay,
    context: *App,
) (engine.Error || error{ OutOfMemory, UnknownImageFormat, ResourceNotFound, ResourceReadError } || Resources.Error)!void {
    var display = context.display;
    self.app = context;

    _ = try display.appendPanel(
        \\panel:panel name "book.picker" spacing 5 vertical hidden
        \\  not_choosable avoid_safe_area scroll vertical
        \\  background_image "white rounded rect" image_corner_radius 14 corner_radius 14
        \\  layout grows grows
        \\  align centre start
        \\  minimum 100 100
        \\  maximum width=620
        \\  pad left=1em right=1em bottom=50 top=0.5em
        \\  on_pressed hide
        \\  {
        \\  panel horizontal layout grows shrinks align centre centre
        \\      pad top=0.5em bottom=1em {
        \\    button:name spacing 0.5em
        \\      icon_default "icon book" never_focus
        \\      icon_size width=1em height=1em
        \\      style tinted
        \\      text "name" hidden style tinted
        \\      layout shrinks shrinks
        \\  }
        \\  panel:ot horizontal_wrap
        \\    layout grows shrinks align centre centre
        \\    spacing 0.4em pad bottom=1em
        \\  panel:nt horizontal_wrap
        \\    layout grows shrinks align centre centre
        \\    spacing 0.4em pad bottom=1em
        \\  label:title text "title" hidden style tinted
        \\    layout grows shrinks align centre centre
        \\    pad bottom=1em
        \\  panel:chapter horizontal_wrap
        \\    layout grows shrinks align centre centre
        \\    spacing 0.4em pad bottom=1em
        \\}
    , BookPickerOverlay, self);

    for (0..50) |_| {
        const button =
            \\button text "hello" hidden
            \\  button_default "white rounded rect"
            \\  image_corner_radius 14 corner_radius 14
            \\  layout shrinks shrinks
            \\  pad 0.3em 0.3em 0.3em 0.3em
            \\  minimum width=2.5em height=2em
            \\  align centre centre
            \\  on_pressed tapBook
        ;
        _ = try self.ot.append(button, BookPickerOverlay, self, display);
        _ = try self.nt.append(button, BookPickerOverlay, self, display);
    }

    for (0..160) |_| {
        const button =
            \\button text "22" hidden
            \\  button_default "white rounded rect"
            \\  image_corner_radius 14 corner_radius 14
            \\  layout shrinks shrinks
            \\  pad 0 0 0 0
            \\  minimum width=2em height=2em
            \\  align centre centre
            \\  on_pressed tapChapter
        ;
        _ = try self.chapter.append(button, BookPickerOverlay, self, display);
    }
}

pub fn show(
    self: *BookPickerOverlay,
    display: *Display,
    _: *Entity,
    _: *const Event,
) error{OutOfMemory}!void {
    try self.panel.setVisibility(display, .visible);
}

pub fn deinit(self: *BookPickerOverlay) void {
    self.* = undefined;
}

pub fn setup(
    self: *BookPickerOverlay,
    module: *modules.Module,
) (error{ OutOfMemory, UnknownImageFormat, ResourceNotFound, ResourceReadError } || engine.Error || Resources.Error)!void {
    self.module = module;
    var iter = module.books();
    var i: usize = 0;

    try self.title.setVisibility(self.app.display, .hidden);
    try self.name.setVisibility(self.app.display, .visible);
    try self.name.setText(self.app.display, module.module.info().name);
    while (iter.next()) |book| {
        if (book == .matthew) {
            iter.i -= 1;
            break;
        }
        const button = self.ot.getChild(i) orelse break;
        i += 1;
        try button.setVisibility(self.app.display, .visible);
        const code = book.info().english_short;
        try button.setText(self.app.display, code);
        button.name = code;
    }
    while (self.ot.getChild(i)) |button| {
        try button.setVisibility(self.app.display, .hidden);
        i += 1;
    }

    i = 0;
    while (iter.next()) |book| {
        const button = self.nt.getChild(i) orelse break;
        i += 1;
        try button.setVisibility(self.app.display, .visible);
        const code = book.info().english_short;
        try button.setText(self.app.display, code);
        button.name = code;
    }
    while (self.nt.getChild(i)) |button| {
        try button.setVisibility(self.app.display, .hidden);
        i += 1;
    }

    i = 0;
    while (self.chapter.getChild(i)) |button| {
        try button.setVisibility(self.app.display, .hidden);
        i += 1;
    }

    const display = self.app.display;
    display.relayout();
}

pub fn hide(
    self: *BookPickerOverlay,
    display: *Display,
    _: *Entity,
    _: *Event,
) error{OutOfMemory}!void {
    try self.panel.setVisibility(display, .hidden);
    debug("hide", .{});
}

pub fn tapModule(
    self: *BookPickerOverlay,
    display: *Display,
    entity: *Entity,
    event: *Event,
) error{OutOfMemory}!void {
    info("Tapped book {s}", .{entity.name});

    const module = praxis.Module.parse(entity.name).value;
    if (try self.app.module_cache.get(self.app.allocator, self.app.io, module)) |m| {
        info("Tapped module {t} - making default", .{module});
        self.app.default_bible = m;
        try self.app.bible_reader_screen.setup(
            self.app.default_bible,
            &self.app.preference.recent_reference,
            self.app.bible_reader_screen.return_screen,
        );
        try self.app.bible_reader_screen.show(display, entity, event);
    } else {
        err("Tapped module {s} - Module not found", .{entity.name});
    }
}

pub fn tapBook(
    self: *BookPickerOverlay,
    display: *Display,
    entity: *Entity,
    _: *Event,
) error{OutOfMemory}!void {
    info("Tapped book {s}", .{entity.name});
    try self.name.setVisibility(self.app.display, .hidden);
    self.chosen_book = Book.parse(entity.name);
    if (self.chosen_book == .unknown) {
        err("invalid button book name: {s}", .{entity.name});
        return;
    }
    var i: usize = 0;
    while (self.ot.getChild(i)) |button| {
        try button.setVisibility(display, .hidden);
        i += 1;
    }
    i = 0;
    while (self.nt.getChild(i)) |button| {
        try button.setVisibility(display, .hidden);
        i += 1;
    }
    try self.title.setVisibility(self.app.display, .visible);
    try self.title.setText(display, self.chosen_book.info().english);

    i = 0;
    var iter = self.module.chapters(self.chosen_book);
    while (iter.next()) |chapter| {
        const button = self.chapter.getChild(i) orelse break;
        i += 1;
        try button.setVisibility(display, .visible);
        const value = self.app.bucket.addFmt("{d}", .{chapter}) catch "";
        try button.setText(display, value);
    }

    while (self.chapter.getChild(i)) |button| {
        try button.setVisibility(display, .hidden);
        i += 1;
    }
}

pub fn tapChapter(
    self: *BookPickerOverlay,
    display: *Display,
    entity: *Entity,
    event: *Event,
) error{OutOfMemory}!void {
    info("Tapped chapter {s}", .{entity.name});
    var i: usize = 0;
    while (self.ot.getChild(i)) |button| {
        try button.setVisibility(display, .hidden);
        i += 1;
    }
    i = 0;
    while (self.nt.getChild(i)) |button| {
        try button.setVisibility(display, .hidden);
        i += 1;
    }

    self.app.preference.recent_reference = .{
        .module = self.module.module,
        .book = self.chosen_book,
        .chapter = std.fmt.parseInt(u16, entity.getText() orelse "1", 10) catch 1,
        .verse = 0,
        .word = 0,
    };
    try self.app.preference.save();
    try self.app.bible_reader_screen.setup(
        self.module,
        &self.app.preference.recent_reference,
        self.app.bible_reader_screen.return_screen,
    );
    try self.app.bible_reader_screen.show(display, entity, event);
    try self.panel.setVisibility(display, .hidden);
}

const std = @import("std");
const Allocator = std.mem.Allocator;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const err = engine.log.err;
const warn = engine.log.warn;
const info = engine.log.info;
const notice = engine.log.notice;
const debug = engine.log.debug;

const praxis = @import("praxis");
const Lexeme = praxis.Lexeme;
const Reference = praxis.Reference;
const Book = praxis.Book;

const modules = @import("modules");

const App = @import("App.zig");
const MenuUI = @import("MenuUI.zig");
const Resources = @import("resources").Resources;
const Lists = @import("Lists.zig");

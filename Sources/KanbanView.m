#import "KanbanView.h"
#import "KanbanBoard.h"

static NSString *ColumnTitle(NPKanbanColumn column) {
    return @[@"To Do", @"Doing", @"Done"][column];
}

static NSBox *BoardSurface(NSColor *color, CGFloat radius) {
    NSBox *box = [[NSBox alloc] initWithFrame:NSZeroRect];
    box.boxType = NSBoxCustom;
    box.borderWidth = 1;
    box.borderColor = NSColor.separatorColor;
    box.cornerRadius = radius;
    box.fillColor = color;
    box.contentViewMargins = NSZeroSize;
    return box;
}

static void FillSurface(NSBox *box, NSView *view) {
    NSView *surface = box.contentView;
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [surface addSubview:view];
    [NSLayoutConstraint activateConstraints:@[
        [view.topAnchor constraintEqualToAnchor:surface.topAnchor],
        [view.leadingAnchor constraintEqualToAnchor:surface.leadingAnchor],
        [view.trailingAnchor constraintEqualToAnchor:surface.trailingAnchor],
        [view.bottomAnchor constraintEqualToAnchor:surface.bottomAnchor],
    ]];
}

@interface NPKanbanDocumentView : NSView
@end

@implementation NPKanbanDocumentView
- (BOOL)isFlipped { return YES; }
@end

@interface NPKanbanView () <NSTextFieldDelegate>
@property (nonatomic, strong) NPKanbanBoard *board;
@property (nonatomic, copy) BOOL (^update)(BOOL (^change)(NPKanbanBoard *candidate));
@property (nonatomic, strong) NSStackView *columns;
@property (nonatomic, copy) NSArray<NSLayoutConstraint *> *compactWidths;
@property (nonatomic, copy) NSArray<NSStackView *> *cardLists;
@property (nonatomic, weak) NSButton *sheetSubmit;
@property (nonatomic) BOOL compact;
@end

@implementation NPKanbanView

- (instancetype)initWithBoard:(NPKanbanBoard *)board
                       update:(BOOL (^)(BOOL (^change)(NPKanbanBoard *candidate)))update {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;
    _update = [update copy];

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:self.bounds];
    scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    scroll.backgroundColor = NSColor.windowBackgroundColor;
    scroll.hasVerticalScroller = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.autohidesScrollers = YES;
    [self addSubview:scroll];

    NSView *document = [[NPKanbanDocumentView alloc] initWithFrame:NSZeroRect];
    document.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.documentView = document;

    _columns = [NSStackView stackViewWithViews:@[]];
    _columns.spacing = 14;
    [document addSubview:_columns];
    NSLayoutConstraint *preferredWidth = [_columns.widthAnchor constraintEqualToAnchor:document.widthAnchor constant:-32];
    preferredWidth.priority = NSLayoutPriorityWindowSizeStayPut - 1;
    [NSLayoutConstraint activateConstraints:@[
        [document.widthAnchor constraintEqualToAnchor:scroll.contentView.widthAnchor],
        [_columns.centerXAnchor constraintEqualToAnchor:document.centerXAnchor],
        [_columns.topAnchor constraintEqualToAnchor:document.topAnchor constant:16],
        [_columns.bottomAnchor constraintEqualToAnchor:document.bottomAnchor constant:-16],
        [_columns.widthAnchor constraintLessThanOrEqualToConstant:1080],
        preferredWidth,
    ]];

    NSMutableArray *widths = [NSMutableArray array];
    NSMutableArray *lists = [NSMutableArray array];
    for (NPKanbanColumn column = NPKanbanColumnToDo; column < NPKanbanColumnCount; column++) {
        NSStackView *cards = [NSStackView stackViewWithViews:@[]];
        cards.orientation = NSUserInterfaceLayoutOrientationVertical;
        cards.alignment = NSLayoutAttributeLeading;
        cards.spacing = 7;

        NSTextField *title = [NSTextField labelWithString:ColumnTitle(column)];
        title.font = [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
        [title setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
        NSButton *add = [NSButton buttonWithTitle:@"Add Card" target:self action:@selector(addCard:)];
        add.controlSize = NSControlSizeSmall;
        add.accessibilityLabel = [@"Add card to " stringByAppendingString:ColumnTitle(column)];
        add.identifier = [NSString stringWithFormat:@"NotepadKanbanAddCard%lu", (unsigned long)column];
        add.tag = column;
        NSStackView *header = [NSStackView stackViewWithViews:@[title, add]];
        header.alignment = NSLayoutAttributeCenterY;
        header.spacing = 6;

        NSStackView *body = [NSStackView stackViewWithViews:@[header, cards]];
        body.orientation = NSUserInterfaceLayoutOrientationVertical;
        body.alignment = NSLayoutAttributeLeading;
        body.spacing = 10;
        body.edgeInsets = NSEdgeInsetsMake(10, 10, 10, 10);
        [header.widthAnchor constraintEqualToAnchor:body.widthAnchor constant:-20].active = YES;
        [cards.widthAnchor constraintEqualToAnchor:header.widthAnchor].active = YES;

        NSBox *panel = BoardSurface(NSColor.controlBackgroundColor, 10);
        panel.identifier = [NSString stringWithFormat:@"NotepadKanbanColumn%lu", (unsigned long)column];
        FillSurface(panel, body);
        [_columns addArrangedSubview:panel];
        [widths addObject:[panel.widthAnchor constraintEqualToAnchor:_columns.widthAnchor]];
        [lists addObject:cards];
    }
    _compactWidths = [widths copy];
    _cardLists = [lists copy];
    [self updateColumnsForWidth];
    [self refreshWithBoard:board];
    return self;
}

- (void)layout {
    [self updateColumnsForWidth];
    [super layout];
}

- (void)updateColumnsForWidth {
    BOOL compact = NSWidth(self.bounds) < 620;
    if (compact == self.compact) return;
    self.compact = compact;
    [NSLayoutConstraint deactivateConstraints:self.compactWidths];
    self.columns.orientation = compact ? NSUserInterfaceLayoutOrientationVertical : NSUserInterfaceLayoutOrientationHorizontal;
    self.columns.alignment = compact ? NSLayoutAttributeLeading : NSLayoutAttributeTop;
    self.columns.distribution = compact ? NSStackViewDistributionFill : NSStackViewDistributionFillEqually;
    if (compact) [NSLayoutConstraint activateConstraints:self.compactWidths];
}

- (void)refreshWithBoard:(NPKanbanBoard *)board {
    self.board = board;
    for (NPKanbanColumn column = NPKanbanColumnToDo; column < NPKanbanColumnCount; column++) {
        NSStackView *list = self.cardLists[column];
        for (NSView *card in list.arrangedSubviews) [card removeFromSuperview];
        NSArray<NSString *> *cards = [board cardsInColumn:column];
        if (cards.count == 0) {
            NSTextField *empty = [NSTextField labelWithString:@"No cards"];
            empty.textColor = NSColor.secondaryLabelColor;
            empty.font = [NSFont systemFontOfSize:12];
            [list addArrangedSubview:empty];
        }
        for (NSUInteger row = 0; row < cards.count; row++) {
            NSView *card = [self cardWithText:cards[row] column:column row:row];
            [list addArrangedSubview:card];
            [card.widthAnchor constraintEqualToAnchor:list.widthAnchor].active = YES;
        }
    }
    [self.window recalculateKeyViewLoop];
}

- (NSView *)cardWithText:(NSString *)text column:(NPKanbanColumn)column row:(NSUInteger)row {
    NSTextField *label = [NSTextField wrappingLabelWithString:text];
    label.font = [NSFont systemFontOfSize:13];
    label.maximumNumberOfLines = 3;
    [label setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSUInteger indexes[] = {column, row};
    NSIndexPath *position = [NSIndexPath indexPathWithIndexes:indexes length:2];
    NSPopUpButton *actions = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
    actions.controlSize = NSControlSizeSmall;
    actions.identifier = [NSString stringWithFormat:@"NotepadKanbanCard%lu-%lu", (unsigned long)column, (unsigned long)row];
    actions.toolTip = @"Card actions";
    actions.accessibilityLabel = [@"Actions for " stringByAppendingString:text];
    [actions addItemWithTitle:@"…"];
    [actions.menu addItem:[self cardAction:@"Edit Card…" selector:@selector(editCard:) position:position]];
    for (NPKanbanColumn destination = NPKanbanColumnToDo; destination < NPKanbanColumnCount; destination++) {
        if (destination == column) continue;
        NSMenuItem *move = [self cardAction:[@"Move to " stringByAppendingString:ColumnTitle(destination)]
                                  selector:@selector(moveCard:) position:position];
        move.tag = destination;
        [actions.menu addItem:move];
    }
    [actions.menu addItem:NSMenuItem.separatorItem];
    [actions.menu addItem:[self cardAction:@"Delete Card…" selector:@selector(deleteCard:) position:position]];
    [actions selectItemAtIndex:0];
    [actions setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSStackView *contents = [NSStackView stackViewWithViews:@[label, actions]];
    contents.alignment = NSLayoutAttributeCenterY;
    contents.edgeInsets = NSEdgeInsetsMake(6, 9, 6, 7);
    contents.spacing = 6;
    NSBox *card = BoardSurface(NSColor.textBackgroundColor, 6);
    FillSurface(card, contents);
    return card;
}

- (NSMenuItem *)cardAction:(NSString *)title selector:(SEL)selector position:(NSIndexPath *)position {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:selector keyEquivalent:@""];
    item.target = self;
    item.representedObject = position;
    return item;
}

- (void)editText:(NSString *)text title:(NSString *)title button:(NSString *)button apply:(void (^)(NSString *))apply {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = title;
    NSTextField *field = [NSTextField textFieldWithString:text];
    field.frame = NSMakeRect(0, 0, 220, 24);
    field.usesSingleLineMode = YES;
    field.accessibilityLabel = @"Card text";
    field.delegate = self;
    alert.accessoryView = field;
    self.sheetSubmit = [alert addButtonWithTitle:button];
    [self updateSheetButtonForText:text];
    [alert addButtonWithTitle:@"Cancel"];
    alert.window.initialFirstResponder = field;
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        self.sheetSubmit = nil;
        if (response == NSAlertFirstButtonReturn) apply(field.stringValue);
    }];
}

- (void)controlTextDidChange:(NSNotification *)notification {
    [self updateSheetButtonForText:[notification.object stringValue]];
}

- (void)updateSheetButtonForText:(NSString *)text {
    self.sheetSubmit.enabled = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0;
}

- (void)addCard:(NSButton *)sender {
    NPKanbanColumn column = sender.tag;
    [self editText:@"" title:[@"Add card to " stringByAppendingString:ColumnTitle(column)] button:@"Add"
              apply:^(NSString *text) {
        self.update(^BOOL(NPKanbanBoard *board) { return [board addCard:text toColumn:column]; });
    }];
}

- (void)editCard:(NSMenuItem *)sender {
    NSIndexPath *position = sender.representedObject;
    NPKanbanColumn column = [position indexAtPosition:0];
    NSUInteger row = [position indexAtPosition:1];
    [self editText:[self.board cardsInColumn:column][row] title:@"Edit card" button:@"Save" apply:^(NSString *text) {
        self.update(^BOOL(NPKanbanBoard *board) { return [board editCardAtIndex:row inColumn:column text:text]; });
    }];
}

- (void)moveCard:(NSMenuItem *)sender {
    NSIndexPath *position = sender.representedObject;
    self.update(^BOOL(NPKanbanBoard *board) {
        return [board moveCardAtIndex:[position indexAtPosition:1] fromColumn:[position indexAtPosition:0] toColumn:sender.tag];
    });
}

- (void)deleteCard:(NSMenuItem *)sender {
    NSIndexPath *position = sender.representedObject;
    NPKanbanColumn column = [position indexAtPosition:0];
    NSUInteger row = [position indexAtPosition:1];
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"Delete this card?";
    alert.informativeText = [self.board cardsInColumn:column][row];
    [alert addButtonWithTitle:@"Cancel"];
    [alert addButtonWithTitle:@"Delete"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response != NSAlertSecondButtonReturn) return;
        self.update(^BOOL(NPKanbanBoard *board) { return [board removeCardAtIndex:row inColumn:column]; });
    }];
}

@end

#import "NotepadSettings.h"
#import "EditorTypography.h"

NSString *const NPThemeDefaultsKey = @"NotepadTheme";
NSString *const NPTextSizeDefaultsKey = @"NotepadTextSize";
NSString *const NPFontDefaultsKey = @"NotepadFont";
NSString *const NPMarkdownDefaultsKey = @"NotepadMarkdown";
NSString *const NPCheckboxesDefaultsKey = @"NotepadCheckboxes";
NSString *const NPSortCompletedDefaultsKey = @"NotepadSortCompleted";
NSString *const NPRestoreTabsDefaultsKey = @"NotepadRestoreTabs";
NSString *const NPAlwaysShowTabsDefaultsKey = @"NotepadAlwaysShowTabs";
NSString *const NPSpellCheckDefaultsKey = @"NotepadSpellCheck";

void NPRegisterSettingsDefaults(NSUserDefaults *defaults) {
    [defaults registerDefaults:@{
        NPThemeDefaultsKey: @(NPThemeSystem),
        NPTextSizeDefaultsKey: @(NPDefaultEditorTextSize()),
        NPFontDefaultsKey: @(NPFontSystem),
        NPMarkdownDefaultsKey: @NO,
        NPCheckboxesDefaultsKey: @NO,
        NPSortCompletedDefaultsKey: @NO,
        NPRestoreTabsDefaultsKey: @NO,
        NPAlwaysShowTabsDefaultsKey: @NO,
        NPSpellCheckDefaultsKey: @NO,
    }];
}

static void FillView(NSView *view, NSView *container) {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [view.topAnchor constraintEqualToAnchor:container.topAnchor],
        [view.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [view.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
        [view.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
    ]];
}

static NSView *SettingsRow(NSString *title, NSView *control) {
    NSTextField *label = [NSTextField wrappingLabelWithString:title];
    label.accessibilityElement = NO;
    [label setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [control setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                      forOrientation:NSLayoutConstraintOrientationHorizontal];
    control.accessibilityLabel = title;

    NSStackView *row = [NSStackView stackViewWithViews:@[label, control]];
    row.alignment = NSLayoutAttributeCenterY;
    row.distribution = NSStackViewDistributionFill;
    row.edgeInsets = NSEdgeInsetsMake(10, 14, 10, 14);
    row.spacing = 12;
    return row;
}

static NSBox *SettingsGroup(NSArray<NSView *> *rows) {
    NSStackView *stack = [NSStackView stackViewWithViews:@[]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.distribution = NSStackViewDistributionFill;
    stack.spacing = 0;
    for (NSView *row in rows) {
        if (stack.arrangedSubviews.count) {
            NSBox *line = [[NSBox alloc] initWithFrame:NSZeroRect];
            line.boxType = NSBoxSeparator;
            [stack addArrangedSubview:line];
            [line.heightAnchor constraintEqualToConstant:1].active = YES;
        }
        [stack addArrangedSubview:row];
    }
    for (NSView *view in stack.arrangedSubviews) {
        [view.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    }

    NSBox *group = [[NSBox alloc] initWithFrame:NSZeroRect];
    group.boxType = NSBoxCustom;
    group.cornerRadius = 9;
    group.fillColor = NSColor.controlBackgroundColor;
    group.borderColor = NSColor.separatorColor;
    group.contentViewMargins = NSZeroSize;
    NSView *content = group.contentView;
    FillView(content, group);
    [content addSubview:stack];
    FillView(stack, content);
    return group;
}

@interface NPSettingsDocumentView : NSView
@end

@implementation NPSettingsDocumentView
- (BOOL)isFlipped { return YES; }
@end

// Each category owns its controls and scroll position for the life of the Settings tab.
@interface NPSettingsSection : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *symbol;
@property (nonatomic, strong) NSScrollView *view;
+ (instancetype)sectionWithTitle:(NSString *)title symbol:(NSString *)symbol rows:(NSArray<NSView *> *)rows;
@end

@implementation NPSettingsSection
+ (instancetype)sectionWithTitle:(NSString *)title symbol:(NSString *)symbol rows:(NSArray<NSView *> *)rows {
    NPSettingsSection *section = [[self alloc] init];
    section.title = title;
    section.symbol = symbol;
    section.view = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    section.view.hasVerticalScroller = YES;
    section.view.scrollerStyle = NSScrollerStyleOverlay;
    section.view.autohidesScrollers = YES;
    section.view.backgroundColor = NSColor.windowBackgroundColor;

    NSView *document = [[NPSettingsDocumentView alloc] initWithFrame:NSZeroRect];
    document.translatesAutoresizingMaskIntoConstraints = NO;
    section.view.documentView = document;

    NSTextField *heading = [NSTextField labelWithString:title];
    heading.font = [NSFont systemFontOfSize:22 weight:NSFontWeightSemibold];
    NSBox *group = SettingsGroup(rows);
    NSStackView *body = [NSStackView stackViewWithViews:@[heading, group]];
    body.orientation = NSUserInterfaceLayoutOrientationVertical;
    body.alignment = NSLayoutAttributeLeading;
    body.distribution = NSStackViewDistributionFill;
    body.spacing = 16;
    [document addSubview:body];

    NSLayoutConstraint *preferredWidth = [body.widthAnchor constraintEqualToAnchor:document.widthAnchor constant:-40];
    // Keep the Settings column centered in the viewport without resizing the window to fit it.
    preferredWidth.priority = NSLayoutPriorityWindowSizeStayPut - 1;
    [NSLayoutConstraint activateConstraints:@[
        [document.widthAnchor constraintEqualToAnchor:section.view.contentView.widthAnchor],
        [body.centerXAnchor constraintEqualToAnchor:document.centerXAnchor],
        [body.topAnchor constraintEqualToAnchor:document.topAnchor constant:22],
        [body.bottomAnchor constraintEqualToAnchor:document.bottomAnchor constant:-22],
        [body.widthAnchor constraintLessThanOrEqualToConstant:560],
        preferredWidth,
        [group.widthAnchor constraintEqualToAnchor:body.widthAnchor],
    ]];
    return section;
}
@end

@interface NPSettingsViewController () <NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic, strong) NSUserDefaults *defaults;
@property (nonatomic, copy) void (^settingsChanged)(void);
@property (nonatomic, copy) void (^wordWrapChanged)(BOOL);
@property (nonatomic, strong) NSArray<NSSwitch *> *featureSwitches;
@property (nonatomic, strong) NSSwitch *sortCompletedSwitch;
@property (nonatomic, strong) NSSwitch *wrapSwitch;
@property (nonatomic, strong) NSSwitch *automaticUpdateChecksSwitch;
@property (nonatomic, strong) NSPopUpButton *themePopup;
@property (nonatomic, strong) NSPopUpButton *fontPopup;
@property (nonatomic, strong) NSTextField *textSizeLabel;
@property (nonatomic, strong) NSStepper *textSizeStepper;
@property (nonatomic, strong) NSArray<NPSettingsSection *> *sections;
@property (nonatomic, strong) NSView *sidebar;
@property (nonatomic, strong) NSTableView *categoryList;
@property (nonatomic, strong) NSPopUpButton *categoryPicker;
@property (nonatomic, strong) NSView *detailHost;
@property (nonatomic, strong) NSScrollView *currentSection;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *wideConstraints;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *compactConstraints;
@property (nonatomic) BOOL compact;
@end

@implementation NPSettingsViewController

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults
                 settingsChanged:(void (^)(void))settingsChanged
                 wordWrapChanged:(void (^)(BOOL))wordWrapChanged {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _defaults = defaults;
        _settingsChanged = [settingsChanged copy];
        _wordWrapChanged = [wordWrapChanged copy];
    }
    return self;
}

- (void)loadView {
    self.sections = [self buildSections];
    self.sidebar = [self buildSidebar];
    self.categoryPicker = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.categoryPicker.identifier = @"NotepadSettingsCategoryPicker";
    self.categoryPicker.accessibilityLabel = @"Settings category";
    [self.categoryPicker addItemsWithTitles:[self.sections valueForKey:@"title"]];
    self.categoryPicker.target = self;
    self.categoryPicker.action = @selector(selectCategory:);
    self.categoryPicker.hidden = YES;

    NSBox *background = [[NSBox alloc] initWithFrame:NSZeroRect];
    background.boxType = NSBoxCustom;
    background.borderWidth = 0;
    background.fillColor = NSColor.windowBackgroundColor;
    background.contentViewMargins = NSZeroSize;
    NSView *root = background.contentView;
    self.detailHost = [[NSView alloc] initWithFrame:NSZeroRect];
    for (NSView *view in @[self.sidebar, self.categoryPicker, self.detailHost]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [root addSubview:view];
    }
    self.wideConstraints = @[
        [self.detailHost.leadingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor],
        [self.detailHost.topAnchor constraintEqualToAnchor:root.topAnchor],
    ];
    self.compactConstraints = @[
        [self.detailHost.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [self.detailHost.topAnchor constraintEqualToAnchor:self.categoryPicker.bottomAnchor constant:4],
    ];
    [NSLayoutConstraint activateConstraints:@[
        [self.sidebar.topAnchor constraintEqualToAnchor:root.topAnchor],
        [self.sidebar.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
        [self.sidebar.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [self.sidebar.widthAnchor constraintEqualToConstant:150],
        [self.categoryPicker.topAnchor constraintEqualToAnchor:root.topAnchor constant:12],
        [self.categoryPicker.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [self.categoryPicker.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-20],
        [self.detailHost.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        [self.detailHost.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
    ]];
    [NSLayoutConstraint activateConstraints:self.wideConstraints];
    self.view = background;
    [self showSectionAtIndex:0];
    [self.categoryList selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];
}

- (void)viewWillLayout {
    [super viewWillLayout];
    BOOL compact = NSWidth(self.view.bounds) < 480;
    if (compact == self.compact) return;
    NSWindow *window = self.view.window;
    BOOL categoryHasFocus = window.firstResponder == self.categoryList || window.firstResponder == self.categoryPicker;
    [NSLayoutConstraint deactivateConstraints:self.compact ? self.compactConstraints : self.wideConstraints];
    self.compact = compact;
    self.sidebar.hidden = compact;
    self.categoryPicker.hidden = !compact;
    [NSLayoutConstraint activateConstraints:compact ? self.compactConstraints : self.wideConstraints];
    if (categoryHasFocus) [self focusSelectedCategory];
}

- (void)focusSelectedCategory {
    NSView *category = self.compact ? (NSView *)self.categoryPicker : self.categoryList;
    [self.view.window makeFirstResponder:category];
}

- (NSView *)buildSidebar {
    NSBox *background = [[NSBox alloc] initWithFrame:NSZeroRect];
    background.boxType = NSBoxCustom;
    background.borderWidth = 0;
    background.fillColor = NSColor.underPageBackgroundColor;
    background.contentViewMargins = NSZeroSize;
    NSView *sidebar = background.contentView;

    NSTextField *title = [NSTextField labelWithString:@"Settings"];
    title.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [sidebar addSubview:title];

    self.categoryList = [[NSTableView alloc] initWithFrame:NSZeroRect];
    self.categoryList.identifier = @"NotepadSettingsCategories";
    self.categoryList.accessibilityLabel = @"Settings categories";
    self.categoryList.style = NSTableViewStyleInset;
    self.categoryList.headerView = nil;
    self.categoryList.backgroundColor = NSColor.clearColor;
    self.categoryList.allowsEmptySelection = NO;
    self.categoryList.rowHeight = 31;
    self.categoryList.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle;
    [self.categoryList addTableColumn:[[NSTableColumn alloc] initWithIdentifier:@"Category"]];
    self.categoryList.dataSource = self;
    self.categoryList.delegate = self;

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.autohidesScrollers = YES;
    scroll.documentView = self.categoryList;
    [sidebar addSubview:scroll];

    NSBox *divider = [[NSBox alloc] initWithFrame:NSZeroRect];
    divider.boxType = NSBoxSeparator;
    divider.translatesAutoresizingMaskIntoConstraints = NO;
    [sidebar addSubview:divider];
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:sidebar.topAnchor constant:16],
        [title.leadingAnchor constraintEqualToAnchor:sidebar.leadingAnchor constant:15],
        [scroll.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:8],
        [scroll.leadingAnchor constraintEqualToAnchor:sidebar.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:divider.leadingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:sidebar.bottomAnchor],
        [divider.widthAnchor constraintEqualToConstant:1],
        [divider.topAnchor constraintEqualToAnchor:sidebar.topAnchor],
        [divider.bottomAnchor constraintEqualToAnchor:sidebar.bottomAnchor],
        [divider.trailingAnchor constraintEqualToAnchor:sidebar.trailingAnchor],
    ]];
    return background;
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)self.sections.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    NPSettingsSection *section = self.sections[row];
    NSTableCellView *cell = [[NSTableCellView alloc] initWithFrame:NSZeroRect];
    NSImageView *icon = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:section.symbol
                                                                   accessibilityDescription:nil]];
    icon.contentTintColor = NSColor.secondaryLabelColor;
    icon.accessibilityElement = NO;
    NSTextField *label = [NSTextField labelWithString:section.title];
    cell.textField = label;
    NSStackView *items = [NSStackView stackViewWithViews:@[icon, label]];
    items.alignment = NSLayoutAttributeCenterY;
    items.spacing = 7;
    items.edgeInsets = NSEdgeInsetsMake(0, 3, 0, 4);
    [cell addSubview:items];
    FillView(items, cell);
    [icon.widthAnchor constraintEqualToConstant:16].active = YES;
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification {
    NSInteger index = self.categoryList.selectedRow;
    if (index >= 0) [self showSectionAtIndex:index];
}

- (void)selectCategory:(NSPopUpButton *)sender {
    NSInteger index = sender.indexOfSelectedItem;
    [self.categoryList selectRowIndexes:[NSIndexSet indexSetWithIndex:index] byExtendingSelection:NO];
    [self showSectionAtIndex:index];
}

- (void)showSectionAtIndex:(NSInteger)index {
    NSScrollView *section = self.sections[index].view;
    [self.categoryPicker selectItemAtIndex:index];
    if (self.currentSection == section) return;
    [self.currentSection removeFromSuperview];
    self.currentSection = section;
    [self.detailHost addSubview:section];
    FillView(section, self.detailHost);
}

- (NSSwitch *)switchWithKey:(NSString *)key {
    NSSwitch *control = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    control.target = self;
    control.action = @selector(changeFeature:);
    control.identifier = key;
    return control;
}

- (NSArray<NPSettingsSection *> *)buildSections {
    NSSwitch *markdown = [self switchWithKey:NPMarkdownDefaultsKey];
    NSSwitch *checkboxes = [self switchWithKey:NPCheckboxesDefaultsKey];
    self.sortCompletedSwitch = [self switchWithKey:NPSortCompletedDefaultsKey];
    self.sortCompletedSwitch.toolTip = @"Turn on Checkboxes to use this setting.";
    self.wrapSwitch = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    self.wrapSwitch.target = self;
    self.wrapSwitch.action = @selector(changeWrap:);
    NSSwitch *spellCheck = [self switchWithKey:NPSpellCheckDefaultsKey];
    NSSwitch *restore = [self switchWithKey:NPRestoreTabsDefaultsKey];
    restore.toolTip = @"Saved drafts can still be recovered from the File menu.";
    NSSwitch *showTabs = [self switchWithKey:NPAlwaysShowTabsDefaultsKey];
    showTabs.toolTip = @"The tab bar still appears when more than one tab is open.";
    self.featureSwitches = @[markdown, checkboxes, self.sortCompletedSwitch, spellCheck, restore, showTabs];
    self.automaticUpdateChecksSwitch = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    self.automaticUpdateChecksSwitch.identifier = @"NotepadAutomaticUpdates";

    return @[
        [NPSettingsSection sectionWithTitle:@"Editing" symbol:@"square.and.pencil" rows:@[
            SettingsRow(@"Markdown formatting", markdown),
            SettingsRow(@"Checkboxes", checkboxes),
            SettingsRow(@"Move completed checkboxes to the bottom", self.sortCompletedSwitch),
            SettingsRow(@"Wrap long lines", self.wrapSwitch),
            SettingsRow(@"Check spelling as you type", spellCheck),
        ]],
        [NPSettingsSection sectionWithTitle:@"Tabs & Drafts" symbol:@"square.on.square" rows:@[
            SettingsRow(@"Restore tabs and drafts on launch", restore),
            SettingsRow(@"Always show the tab bar", showTabs),
        ]],
        [NPSettingsSection sectionWithTitle:@"Appearance" symbol:@"textformat" rows:[self appearanceRows]],
        [NPSettingsSection sectionWithTitle:@"Updates" symbol:@"arrow.down.circle" rows:@[
            SettingsRow(@"Automatically check for updates", self.automaticUpdateChecksSwitch),
        ]],
    ];
}

- (NSArray<NSView *> *)appearanceRows {
    self.themePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.themePopup addItemsWithTitles:@[@"System", @"Light", @"Dark", @"Paper"]];
    self.themePopup.target = self;
    self.themePopup.action = @selector(changeTheme:);

    self.fontPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.fontPopup addItemsWithTitles:@[@"System", @"Monospaced", @"Comic Sans MS"]];
    self.fontPopup.itemArray[0].tag = NPFontSystem;
    self.fontPopup.itemArray[1].tag = NPFontMonospaced;
    self.fontPopup.itemArray[2].tag = NPFontComicSans;
    self.fontPopup.autoenablesItems = NO;
    self.fontPopup.target = self;
    self.fontPopup.action = @selector(changeFont:);

    self.textSizeLabel = [NSTextField labelWithString:@""];
    self.textSizeLabel.alignment = NSTextAlignmentRight;
    self.textSizeStepper = [[NSStepper alloc] initWithFrame:NSZeroRect];
    self.textSizeStepper.minValue = NPConstrainEditorTextSize(1);
    self.textSizeStepper.maxValue = NPConstrainEditorTextSize(100);
    self.textSizeStepper.increment = 1;
    self.textSizeStepper.valueWraps = NO;
    self.textSizeStepper.target = self;
    self.textSizeStepper.action = @selector(changeTextSize:);
    self.textSizeStepper.accessibilityLabel = @"Text size";

    NSStackView *textSize = [NSStackView stackViewWithViews:@[self.textSizeLabel, self.textSizeStepper]];
    textSize.alignment = NSLayoutAttributeCenterY;
    textSize.spacing = 6;
    [textSize setHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self.textSizeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:42].active = YES;

    return @[
        SettingsRow(@"Theme", self.themePopup),
        SettingsRow(@"Font", self.fontPopup),
        SettingsRow(@"Text size", textSize),
    ];
}

- (void)bindAutomaticUpdateChecksToUpdater:(SPUUpdater *)updater {
    (void)self.view;
    [self.automaticUpdateChecksSwitch bind:NSValueBinding toObject:updater
                               withKeyPath:@"automaticallyChecksForUpdates" options:nil];
}

- (void)dealloc {
    if ([self.automaticUpdateChecksSwitch infoForBinding:NSValueBinding]) {
        [self.automaticUpdateChecksSwitch unbind:NSValueBinding];
    }
}

- (void)refreshWithWordWrap:(BOOL)wordWrap {
    (void)self.view;
    for (NSSwitch *control in self.featureSwitches) {
        control.state = [self.defaults boolForKey:control.identifier] ? NSControlStateValueOn : NSControlStateValueOff;
    }
    self.sortCompletedSwitch.enabled = [self.defaults boolForKey:NPCheckboxesDefaultsKey];
    self.wrapSwitch.state = wordWrap ? NSControlStateValueOn : NSControlStateValueOff;

    NSInteger theme = [self.defaults integerForKey:NPThemeDefaultsKey];
    NSInteger themeIndex = theme >= NPThemeSystem && theme <= NPThemePaper ? theme : NPThemeSystem;
    [self.themePopup selectItemAtIndex:themeIndex];

    NSInteger font = [self.defaults integerForKey:NPFontDefaultsKey];
    NSMenuItem *comicSans = [self.fontPopup.menu itemWithTag:NPFontComicSans];
    comicSans.enabled = NPComicSansFontName() != nil;
    if (![self.fontPopup.menu itemWithTag:font].enabled) font = NPFontSystem;
    [self.fontPopup selectItemWithTag:font];

    [self displayTextSize:NPConstrainEditorTextSize([self.defaults doubleForKey:NPTextSizeDefaultsKey])];
}

- (void)displayTextSize:(CGFloat)size {
    self.textSizeStepper.doubleValue = size;
    self.textSizeLabel.stringValue = [NSString stringWithFormat:@"%@ pt",
        [NSNumberFormatter localizedStringFromNumber:@(size) numberStyle:NSNumberFormatterDecimalStyle]];
}

- (void)changeFeature:(NSSwitch *)sender {
    [self.defaults setBool:sender.state == NSControlStateValueOn forKey:sender.identifier];
    self.sortCompletedSwitch.enabled = [self.defaults boolForKey:NPCheckboxesDefaultsKey];
    self.settingsChanged();
}

- (void)changeWrap:(NSSwitch *)sender {
    self.wordWrapChanged(sender.state == NSControlStateValueOn);
}

- (void)changeTheme:(NSPopUpButton *)sender {
    [self.defaults setInteger:sender.indexOfSelectedItem forKey:NPThemeDefaultsKey];
    self.settingsChanged();
}

- (void)changeFont:(NSPopUpButton *)sender {
    [self.defaults setInteger:sender.selectedItem.tag forKey:NPFontDefaultsKey];
    self.settingsChanged();
}

- (void)changeTextSize:(NSStepper *)sender {
    CGFloat size = NPConstrainEditorTextSize(sender.doubleValue);
    [self.defaults setDouble:size forKey:NPTextSizeDefaultsKey];
    [self displayTextSize:size];
    self.settingsChanged();
}

@end

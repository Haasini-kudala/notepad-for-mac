#import "TabStrip.h"

@interface NPTabScroller : NSScrollView
@end

@implementation NPTabScroller
- (void)scrollWheel:(NSEvent *)event {
    NSClipView *clip = self.contentView;
    if (event.scrollingDeltaX == 0 && event.scrollingDeltaY != 0 &&
        NSWidth(self.documentView.frame) > NSWidth(clip.bounds)) {
        NSRect bounds = clip.bounds;
        bounds.origin.x -= event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 12);
        [clip scrollToPoint:[clip constrainBoundsRect:bounds].origin];
        [self reflectScrolledClipView:clip];
        return;
    }
    [super scrollWheel:event];
}
@end

@implementation NPTabStrip {
    NPTabScroller *_scroller;
    NSButton *_newTabButton;
    __weak NSView *_settingsTab;
    __weak NSView *_selectedTab;
    CGFloat _scrollbarHeight;
}

- (instancetype)initWithNewTabButton:(NSButton *)button {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        _newTabButton = button;
        _scroller = [[NPTabScroller alloc] initWithFrame:NSZeroRect];
        _scroller.drawsBackground = NO;
        _scroller.hasHorizontalScroller = YES;
        _scroller.autohidesScrollers = YES;
        _scroller.documentView = [[NSView alloc] initWithFrame:NSZeroRect];
        [self addSubview:_scroller];
        [self addSubview:button];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(scrollerStyleChanged:)
                                                   name:NSPreferredScrollerStyleDidChangeNotification object:nil];
    }
    return self;
}

- (NSView *)tabDocument {
    return _scroller.documentView;
}

- (NSSize)intrinsicContentSize {
    return NSMakeSize(NSViewNoIntrinsicMetric, 40 + _scrollbarHeight);
}

- (void)scrollerStyleChanged:(NSNotification *)notification {
    _scroller.scrollerStyle = NSScroller.preferredScrollerStyle;
    [self fitTabs];
}

- (void)updateLayoutWithSettingsTab:(NSView *)settingsTab selectedTab:(NSView *)selectedTab {
    _settingsTab = settingsTab;
    _selectedTab = selectedTab;
    [self fitTabs];
}

- (void)resizeSubviewsWithOldSize:(NSSize)oldSize {
    [super resizeSubviewsWithOldSize:oldSize];
    [self fitTabs];
}

- (void)fitTabs {
    const CGFloat leading = 9, trailing = 8, buttonGap = 5, buttonWidth = 32;
    const CGFloat gap = 3, minimumWidth = 80;
    CGFloat available = MAX(0, NSWidth(self.bounds) - leading - buttonGap - buttonWidth - trailing);
    NSArray<NSView *> *tabs = self.tabDocument.subviews;
    NSUInteger count = tabs.count;
    CGFloat usable = MAX(0, available - gap * (count ? count - 1 : 0));
    BOOL hasSettings = _settingsTab && _settingsTab.superview == self.tabDocument;
    NSUInteger noteCount = hasSettings ? count - 1 : count;
    CGFloat settingsWidth = hasSettings ? MIN(104, MAX(minimumWidth, floor(usable / count))) : 0;
    CGFloat noteWidth = noteCount ? MIN(166, MAX(minimumWidth, floor((usable - settingsWidth) / noteCount))) : 0;

    CGFloat x = 0;
    for (NSView *tab in tabs) {
        CGFloat width = tab == _settingsTab ? settingsWidth : noteWidth;
        tab.frame = NSMakeRect(x, 0, width, 32);
        x += width + gap;
    }
    CGFloat documentWidth = count ? x - gap : 0;
    CGFloat viewport = MIN(available, documentWidth);
    // A non-overlay scrollbar needs its own space below the tab buttons.
    CGFloat scrollbarHeight = 0;
    if (documentWidth > viewport && _scroller.scrollerStyle == NSScrollerStyleLegacy) {
        scrollbarHeight = [NSScroller scrollerWidthForControlSize:_scroller.horizontalScroller.controlSize
                                                    scrollerStyle:NSScrollerStyleLegacy];
    }
    if (scrollbarHeight != _scrollbarHeight) {
        _scrollbarHeight = scrollbarHeight;
        [self invalidateIntrinsicContentSize];
    }
    CGFloat centerY = NSMidY(self.bounds);
    CGFloat scrollerHeight = 32 + scrollbarHeight;
    _scroller.frame = NSMakeRect(leading, centerY - scrollerHeight / 2, viewport, scrollerHeight);
    self.tabDocument.frame = NSMakeRect(0, 0, documentWidth, 32);
    _newTabButton.frame = NSMakeRect(leading + viewport + buttonGap, centerY + scrollbarHeight / 2 - 15, buttonWidth, 30);
    if (_selectedTab) [self.tabDocument scrollRectToVisible:_selectedTab.frame];
}
@end

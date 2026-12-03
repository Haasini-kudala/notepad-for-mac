#import "TabStrip.h"

@interface NPTabScroller : NSScrollView
@end

@implementation NPTabScroller
- (void)scrollWheel:(NSEvent *)event {
    NSClipView *clip = self.contentView;
    if (self.hasHorizontalScroller && event.scrollingDeltaX == 0 && event.scrollingDeltaY != 0 &&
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
    NSArray<NSView *> *_utilityTabs;
    __weak NSView *_selectedTab;
    CGFloat _scrollbarHeight;
    __weak NSView *_draggedTab;
    NSBox *_insertionIndicator;
    NSTimer *_dragTimer;
    NSPoint _dragPoint;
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
        _insertionIndicator = [[NSBox alloc] initWithFrame:NSZeroRect];
        _insertionIndicator.boxType = NSBoxCustom;
        _insertionIndicator.borderWidth = 0;
        _insertionIndicator.cornerRadius = 1;
        _insertionIndicator.fillColor = NSColor.controlAccentColor;
        _insertionIndicator.hidden = YES;
        _insertionIndicator.accessibilityElement = NO;
        [self addSubview:_insertionIndicator];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(scrollerStyleChanged:)
                                                   name:NSPreferredScrollerStyleDidChangeNotification object:nil];
    }
    return self;
}

- (NSView *)tabDocument {
    return _scroller.documentView;
}

- (NSSize)intrinsicContentSize {
    if (self.showsTabsInSidebar) return NSMakeSize(NSViewNoIntrinsicMetric, NSViewNoIntrinsicMetric);
    return NSMakeSize(NSViewNoIntrinsicMetric, 40 + _scrollbarHeight);
}

- (void)setShowsTabsInSidebar:(BOOL)showsTabsInSidebar {
    if (_showsTabsInSidebar == showsTabsInSidebar) return;
    [self cancelTabDrag];
    _showsTabsInSidebar = showsTabsInSidebar;
    _scroller.hasHorizontalScroller = !showsTabsInSidebar;
    _scroller.hasVerticalScroller = showsTabsInSidebar;
    [self invalidateIntrinsicContentSize];
    [self fitTabs];
}

- (void)enableDraggingForTabButton:(NSButton *)button {
    if (self.showsTabsInSidebar) return;
    NSPanGestureRecognizer *pan = [[NSPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleTabDrag:)];
    pan.delaysPrimaryMouseButtonEvents = YES;
    [button addGestureRecognizer:pan];
}

- (void)dealloc {
    [_dragTimer invalidate];
}

- (void)cancelTabDrag {
    [_dragTimer invalidate];
    _dragTimer = nil;
    _draggedTab = nil;
    _insertionIndicator.hidden = YES;
}

- (NSRect)visibleTabRow {
    return [self convertRect:_scroller.contentView.bounds fromView:_scroller.contentView];
}

- (NSUInteger)insertionIndexAtPoint:(NSPoint)point {
    if (self.showsTabsInSidebar) return NSNotFound;
    NSRect row = [self visibleTabRow];
    NSRect dropArea = NSMakeRect(NSMinX(self.bounds), NSMinY(row), NSWidth(self.bounds), NSHeight(row));
    if (!NSPointInRect(point, dropArea) || NSPointInRect(point, _newTabButton.frame)) return NSNotFound;
    CGFloat documentX = [self.tabDocument convertPoint:point fromView:self].x;
    NSUInteger index = 0;
    for (NSView *tab in self.tabDocument.subviews) {
        if ([_utilityTabs containsObject:tab] || documentX < NSMidX(tab.frame)) break;
        index++;
    }
    return index;
}

- (void)updateDropIndicator {
    NSUInteger index = [self insertionIndexAtPoint:_dragPoint];
    NSArray<NSView *> *tabs = self.tabDocument.subviews;
    if (index == NSNotFound || !tabs.count) {
        _insertionIndicator.hidden = YES;
        return;
    }
    CGFloat boundary = index < tabs.count ? NSMinX(tabs[index].frame) - 1.5 : NSMaxX(tabs.lastObject.frame);
    CGFloat x = [self convertPoint:NSMakePoint(boundary, 0) fromView:self.tabDocument].x;
    NSRect row = [self visibleTabRow];
    x = MAX(NSMinX(row) + 1, MIN(NSMaxX(row) - 1, x));
    _insertionIndicator.frame = NSMakeRect(x - 1, NSMinY(row) + 3, 2, MAX(0, NSHeight(row) - 6));
    _insertionIndicator.hidden = NO;
}

- (void)scrollDuringTabDrag {
    NSRect row = [self visibleTabRow];
    if (!NSPointInRect(_dragPoint, row)) return;
    const CGFloat edge = 20, step = 12;
    CGFloat delta = 0;
    if (_dragPoint.x < NSMinX(row) + edge) delta = -step;
    else if (_dragPoint.x > NSMaxX(row) - edge) delta = step;
    if (!delta) return;
    NSClipView *clip = _scroller.contentView;
    NSRect bounds = clip.bounds;
    bounds.origin.x += delta;
    [clip scrollToPoint:[clip constrainBoundsRect:bounds].origin];
    [_scroller reflectScrolledClipView:clip];
    [self updateDropIndicator];
}

- (void)handleTabDrag:(NSPanGestureRecognizer *)pan {
    if (self.showsTabsInSidebar) return;
    NSView *tab = pan.view.superview;
    switch (pan.state) {
        case NSGestureRecognizerStateBegan: {
            if (tab.superview != self.tabDocument) return;
            [self cancelTabDrag];
            _draggedTab = tab;
            __weak NPTabStrip *strip = self;
            _dragTimer = [NSTimer timerWithTimeInterval:1.0 / 30 repeats:YES block:^(NSTimer *timer) {
                [strip scrollDuringTabDrag];
            }];
            [NSRunLoop.mainRunLoop addTimer:_dragTimer forMode:NSRunLoopCommonModes];
            _dragPoint = [pan locationInView:self];
            [self updateDropIndicator];
            break;
        }
        case NSGestureRecognizerStateChanged:
            if (tab != _draggedTab) return;
            _dragPoint = [pan locationInView:self];
            [self updateDropIndicator];
            break;
        case NSGestureRecognizerStateEnded: {
            if (tab != _draggedTab) return;
            NSUInteger index = [self insertionIndexAtPoint:[pan locationInView:self]];
            [self cancelTabDrag];
            if (index != NSNotFound && self.reorderTab) self.reorderTab(tab, index);
            break;
        }
        case NSGestureRecognizerStateCancelled:
        case NSGestureRecognizerStateFailed:
            if (tab == _draggedTab) [self cancelTabDrag];
            break;
        default:
            break;
    }
}

- (void)scrollerStyleChanged:(NSNotification *)notification {
    _scroller.scrollerStyle = NSScroller.preferredScrollerStyle;
    [self fitTabs];
}

- (void)updateLayoutWithUtilityTabs:(NSArray<NSView *> *)utilityTabs selectedTab:(NSView *)selectedTab {
    _utilityTabs = [utilityTabs copy];
    _selectedTab = selectedTab;
    [self fitTabs];
}

- (void)resizeSubviewsWithOldSize:(NSSize)oldSize {
    [super resizeSubviewsWithOldSize:oldSize];
    [self fitTabs];
}

- (void)fitTabs {
    if (self.showsTabsInSidebar) [self fitSidebarTabs];
    else [self fitTopTabs];
    if (_selectedTab.superview == self.tabDocument) [self.tabDocument scrollRectToVisible:_selectedTab.frame];
}

- (void)fitSidebarTabs {
    const CGFloat inset = 8, toolbarHeight = 38, buttonWidth = 32, buttonHeight = 30;
    const CGFloat rowHeight = 32, gap = 3;
    NSSize size = self.bounds.size;
    _newTabButton.frame = NSMakeRect(MAX(0, size.width - inset - buttonWidth),
                                     MAX(0, size.height - buttonHeight - 4), buttonWidth, buttonHeight);
    _scroller.frame = NSMakeRect(inset, inset, MAX(0, size.width - 2 * inset),
                                 MAX(0, size.height - toolbarHeight - inset));

    NSArray<NSView *> *tabs = self.tabDocument.subviews;
    CGFloat rowsHeight = tabs.count ? tabs.count * (rowHeight + gap) - gap : 0;
    CGFloat documentHeight = MAX(rowsHeight, NSHeight(_scroller.contentView.bounds));
    [self.tabDocument setFrameSize:NSMakeSize(NSWidth(_scroller.contentView.bounds), documentHeight)];
    [_scroller tile];
    CGFloat documentWidth = NSWidth(_scroller.contentView.bounds);
    [self.tabDocument setFrameSize:NSMakeSize(documentWidth, documentHeight)];

    // Legacy scroll bars shrink the clip view. Reserve room for overlay scroll bars only.
    CGFloat rowWidth = documentWidth;
    if (_scroller.scrollerStyle == NSScrollerStyleOverlay && rowsHeight > NSHeight(_scroller.contentView.bounds)) {
        CGFloat scrollerWidth = [NSScroller scrollerWidthForControlSize:_scroller.verticalScroller.controlSize
                                                         scrollerStyle:NSScrollerStyleOverlay];
        rowWidth = MAX(0, rowWidth - scrollerWidth);
    }
    CGFloat y = documentHeight - rowHeight;
    for (NSView *tab in tabs) {
        tab.frame = NSMakeRect(0, y, rowWidth, rowHeight);
        y -= rowHeight + gap;
    }
}

- (void)fitTopTabs {
    const CGFloat leading = 9, trailing = 8, buttonGap = 5, buttonWidth = 32;
    const CGFloat gap = 3, minimumWidth = 80;
    CGFloat available = MAX(0, NSWidth(self.bounds) - leading - buttonGap - buttonWidth - trailing);
    NSArray<NSView *> *tabs = self.tabDocument.subviews;
    NSUInteger count = tabs.count;
    CGFloat usable = MAX(0, available - gap * (count ? count - 1 : 0));
    NSUInteger utilityCount = 0;
    for (NSView *tab in _utilityTabs) {
        if (tab.superview == self.tabDocument) utilityCount++;
    }
    NSUInteger noteCount = count - utilityCount;
    CGFloat utilityWidth = utilityCount ? MIN(104, MAX(minimumWidth, floor(usable / count))) : 0;
    CGFloat noteWidth = noteCount ? MIN(166, MAX(minimumWidth, floor((usable - utilityWidth * utilityCount) / noteCount))) : 0;

    CGFloat x = 0;
    for (NSView *tab in tabs) {
        CGFloat width = [_utilityTabs containsObject:tab] ? utilityWidth : noteWidth;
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
}
@end

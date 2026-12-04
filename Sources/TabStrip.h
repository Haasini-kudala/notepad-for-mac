#import <AppKit/AppKit.h>

@interface NPTabStrip : NSView
@property (nonatomic, readonly) NSView *tabDocument;
@property (nonatomic) BOOL showsTabsInSidebar;
@property (nonatomic, copy) void (^selectTab)(NSView *tab);
@property (nonatomic, copy) void (^reorderTab)(NSView *tab, NSUInteger insertionIndex);
- (instancetype)initWithNewTabButton:(NSButton *)button;
- (void)updateLayoutWithUtilityTabs:(NSArray<NSView *> *)utilityTabs selectedTab:(NSView *)selectedTab;
- (void)enableDraggingForTabButton:(NSButton *)button;
- (void)cancelTabDrag;
@end

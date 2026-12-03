#import <AppKit/AppKit.h>

@interface NPTabStrip : NSView
@property (nonatomic, readonly) NSView *tabDocument;
- (instancetype)initWithNewTabButton:(NSButton *)button;
- (void)updateLayoutWithSettingsTab:(NSView *)settingsTab selectedTab:(NSView *)selectedTab;
@end

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

@class NPKanbanBoard;

@interface NPKanbanView : NSView
- (instancetype)initWithBoard:(NPKanbanBoard *)board
                       update:(BOOL (^)(BOOL (^change)(NPKanbanBoard *candidate)))update;
- (void)refreshWithBoard:(NPKanbanBoard *)board;
@end

NS_ASSUME_NONNULL_END

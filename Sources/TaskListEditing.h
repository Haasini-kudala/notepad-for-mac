#import <Foundation/Foundation.h>
#import "LiveFormatting.h"

NS_ASSUME_NONNULL_BEGIN

// Returns a replacement for the adjacent task siblings, including their children.
NSAttributedString * _Nullable NPTaskListByToggling(NSAttributedString *document,
                                                   NPBlockStyle trailingBlock,
                                                   NSUInteger trailingListLevel,
                                                   NSRange selection,
                                                   NSUInteger targetParagraphLocation,
                                                   BOOL sortCompletedTasks,
                                                   NSRange *replacementRange,
                                                   NSRange *newSelection,
                                                   NPBlockStyle *newTrailingBlock,
                                                   NSUInteger *newTrailingListLevel);

// Adds an unchecked sibling if continuing the target task would put it below completed tasks.
NSAttributedString * _Nullable NPTaskListByInsertingUnchecked(NSAttributedString *document,
                                                             NPBlockStyle trailingBlock,
                                                             NSUInteger trailingListLevel,
                                                             NSUInteger targetParagraphLocation,
                                                             NSRange *replacementRange,
                                                             NSRange *newSelection,
                                                             NPBlockStyle *newTrailingBlock,
                                                             NSUInteger *newTrailingListLevel);

// Moves a task and its children before or after a sibling. Returns nil for an invalid or unchanged move.
// insertionLocation, when supplied, is the indicated boundary in the original document.
NSAttributedString * _Nullable NPTaskListByMoving(NSAttributedString *document,
                                                 NPBlockStyle trailingBlock,
                                                 NSUInteger trailingListLevel,
                                                 NSRange selection,
                                                 NSUInteger sourceParagraphLocation,
                                                 NSUInteger destinationParagraphLocation,
                                                 BOOL insertAfter,
                                                 BOOL sortCompletedTasks,
                                                 NSRange *replacementRange,
                                                 NSRange *newSelection,
                                                 NPBlockStyle *newTrailingBlock,
                                                 NSUInteger *newTrailingListLevel,
                                                 NSUInteger * _Nullable insertionLocation);

NS_ASSUME_NONNULL_END

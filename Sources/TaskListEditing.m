#import "TaskListEditing.h"

static BOOL IsTask(NPBlockStyle style) {
    return style == NPBlockTaskUnchecked || style == NPBlockTaskChecked;
}

static BOOL IsList(NPBlockStyle style) {
    return IsTask(style) || style == NPBlockBullet || style == NPBlockNumbered;
}

@interface NPTaskParagraph : NSObject
@property (nonatomic) NSRange range;
@property (nonatomic) NSUInteger contentEnd;
@property (nonatomic) NPBlockStyle style;
@property (nonatomic) NSUInteger level;
@end
@implementation NPTaskParagraph
@end

@interface NPTaskUnit : NSObject
@property (nonatomic) NSRange originalRange;
@property (nonatomic) NSUInteger originalBodyLength;
@property (nonatomic, strong) NSMutableAttributedString *body;
@property (nonatomic, copy) NSDictionary<NSAttributedStringKey, id> *endingAttributes;
@property (nonatomic, strong) NSAttributedString *originalSeparator;
@property (nonatomic) NPBlockStyle style;
@property (nonatomic) NSUInteger level;
@property (nonatomic) NSUInteger outputLocation;
@property (nonatomic) NSUInteger outputSeparatorLength;
@property (nonatomic) BOOL expandsLeadingLineBreak;
@end
@implementation NPTaskUnit
@end

static NSArray<NPTaskParagraph *> *Paragraphs(NSAttributedString *document, NPBlockStyle trailingBlock,
                                             NSUInteger trailingListLevel) {
    NSMutableArray<NPTaskParagraph *> *paragraphs = [NSMutableArray array];
    NSString *text = document.string;
    NSUInteger position = 0;
    BOOL endsWithNewline = text.length == 0;
    while (position < text.length) {
        NSUInteger end;
        NSUInteger contentEnd;
        [text getParagraphStart:NULL end:&end contentsEnd:&contentEnd forRange:NSMakeRange(position, 0)];
        NPTaskParagraph *paragraph = [[NPTaskParagraph alloc] init];
        paragraph.range = NSMakeRange(position, end - position);
        paragraph.contentEnd = contentEnd;
        paragraph.style = [[document attribute:NPBlockStyleAttribute atIndex:position effectiveRange:NULL] unsignedIntegerValue];
        paragraph.level = MIN(NPMaxListLevel, [[document attribute:NPListLevelAttribute atIndex:position effectiveRange:NULL] unsignedIntegerValue]);
        [paragraphs addObject:paragraph];
        endsWithNewline = contentEnd < end;
        position = end;
    }
    if (endsWithNewline) {
        NPTaskParagraph *paragraph = [[NPTaskParagraph alloc] init];
        paragraph.range = NSMakeRange(text.length, 0);
        paragraph.contentEnd = text.length;
        paragraph.style = trailingBlock;
        paragraph.level = MIN(NPMaxListLevel, trailingListLevel);
        [paragraphs addObject:paragraph];
    }
    return paragraphs;
}

static BOOL InSiblingList(NPTaskParagraph *paragraph, NSUInteger level) {
    return IsList(paragraph.style) && paragraph.level >= level &&
        (paragraph.level > level || IsTask(paragraph.style));
}

static NSUInteger MappedPosition(NSUInteger position, BOOL preferPrevious,
                                 NSArray<NPTaskUnit *> *units, NSUInteger documentLength,
                                 NSUInteger replacementEnd, NSUInteger outputEnd) {
    // A position at a task start follows that task, including a final empty task.
    if (!preferPrevious) {
        for (NPTaskUnit *unit in units) {
            if (position == unit.originalRange.location) return unit.outputLocation;
        }
    }
    for (NPTaskUnit *unit in units) {
        NSUInteger start = unit.originalRange.location;
        NSUInteger end = NSMaxRange(unit.originalRange);
        BOOL contains = position >= start && position < end;
        BOOL endsHere = position == end && (preferPrevious || end == documentLength);
        if (!contains && !endsHere) continue;
        NSUInteger offset = position - start;
        if (offset <= unit.originalBodyLength) {
            return unit.outputLocation + offset + (offset > 0 && unit.expandsLeadingLineBreak);
        }
        NSUInteger separatorOffset = offset - unit.originalBodyLength;
        return unit.outputLocation + unit.body.length + unit.expandsLeadingLineBreak +
            MIN(separatorOffset, unit.outputSeparatorLength);
    }
    return position < replacementEnd ? position : outputEnd + position - replacementEnd;
}

typedef NS_ENUM(NSUInteger, NPTaskListEdit) {
    NPTaskListToggle,
    NPTaskListToggleAndSort,
    NPTaskListInsertUnchecked,
    NPTaskListMove,
    NPTaskListMoveAndSort,
};

typedef struct {
    NSUInteger destinationLocation;
    BOOL insertAfter;
    NSUInteger insertionLocation;
} NPTaskMove;

static NSArray<NPTaskUnit *> *MoveTaskUnit(NSArray<NPTaskUnit *> *units, NSUInteger sourceLocation,
                                           NPTaskMove *move, BOOL sortCompletedTasks) {
    NSUInteger source = NSNotFound;
    NSUInteger destination = NSNotFound;
    for (NSUInteger index = 0; index < units.count; index++) {
        NSUInteger location = units[index].originalRange.location;
        if (location == sourceLocation) source = index;
        if (location == move->destinationLocation) destination = index;
    }
    if (source == NSNotFound || destination == NSNotFound || source == destination) return nil;

    NPTaskUnit *task = units[source];
    NPTaskUnit *sibling = units[destination];
    if (sortCompletedTasks && task.style != sibling.style) return nil;
    NSUInteger slot = destination + move->insertAfter;
    NSUInteger movedIndex = slot - (source < slot);
    if (movedIndex == source) return nil;

    NSMutableArray<NPTaskUnit *> *ordered = [units mutableCopy];
    [ordered removeObjectAtIndex:source];
    [ordered insertObject:task atIndex:movedIndex];
    move->insertionLocation = move->insertAfter ? NSMaxRange(sibling.originalRange) : sibling.originalRange.location;
    return ordered;
}

static NSAttributedString *EditTaskList(NSAttributedString *document, NPBlockStyle trailingBlock,
                                        NSUInteger trailingListLevel, NSRange selection,
                                        NSUInteger targetParagraphLocation, NPTaskListEdit edit,
                                        NPTaskMove *move,
                                        NSRange *replacementRange, NSRange *newSelection,
                                        NPBlockStyle *newTrailingBlock, NSUInteger *newTrailingListLevel,
                                        NSUInteger *updatedTaskLocation) {
    if (updatedTaskLocation) *updatedTaskLocation = NSNotFound;
    *newTrailingBlock = trailingBlock;
    *newTrailingListLevel = trailingListLevel;
    selection.location = MIN(selection.location, document.length);
    selection.length = MIN(selection.length, document.length - selection.location);
    *newSelection = selection;
    *replacementRange = NSMakeRange(0, 0);
    if (targetParagraphLocation > document.length) return nil;

    NSArray<NPTaskParagraph *> *paragraphs = Paragraphs(document, trailingBlock, trailingListLevel);
    NSUInteger target = NSNotFound;
    for (NSUInteger index = 0; index < paragraphs.count; index++) {
        if (paragraphs[index].range.location == targetParagraphLocation) {
            target = index;
            break;
        }
    }
    if (target == NSNotFound || !IsTask(paragraphs[target].style)) return nil;
    NSUInteger level = paragraphs[target].level;
    NSUInteger first = target;
    NSUInteger scan = target;
    while (scan > 0 && InSiblingList(paragraphs[scan - 1], level)) {
        scan--;
        if (paragraphs[scan].level == level) first = scan;
    }
    NSUInteger end = target + 1;
    while (end < paragraphs.count && InSiblingList(paragraphs[end], level)) end++;

    BOOL inserting = edit == NPTaskListInsertUnchecked;
    if (inserting) {
        BOOL followsCompleted = NO;
        for (NSUInteger index = first; index <= target; index++) {
            NPTaskParagraph *paragraph = paragraphs[index];
            if (paragraph.level == level && paragraph.style == NPBlockTaskChecked) {
                followsCompleted = YES;
                break;
            }
        }
        if (!followsCompleted) return nil;
    }

    NSMutableArray<NPTaskUnit *> *units = [NSMutableArray array];
    NSMutableArray<NSString *> *separators = [NSMutableArray array];
    NSUInteger index = first;
    while (index < end) {
        NSUInteger next = index + 1;
        while (next < end && paragraphs[next].level > level) next++;
        NPTaskParagraph *head = paragraphs[index];
        NPTaskParagraph *last = paragraphs[next - 1];
        NPTaskUnit *unit = [[NPTaskUnit alloc] init];
        unit.originalRange = NSMakeRange(head.range.location, NSMaxRange(last.range) - head.range.location);
        unit.originalBodyLength = last.contentEnd - head.range.location;
        unit.body = [[document attributedSubstringFromRange:NSMakeRange(head.range.location, unit.originalBodyLength)] mutableCopy];
        unit.style = head.style;
        unit.level = head.level;
        if (last.range.length) {
            unit.endingAttributes = [document attributesAtIndex:last.range.location effectiveRange:NULL];
        } else {
            NSMutableDictionary *attributes = [NSMutableDictionary dictionary];
            attributes[NPBlockStyleAttribute] = @(last.style);
            if (last.level) attributes[NPListLevelAttribute] = @(last.level);
            unit.endingAttributes = attributes;
        }
        if (!move && !inserting && index == target) {
            unit.style = head.style == NPBlockTaskChecked ? NPBlockTaskUnchecked : NPBlockTaskChecked;
            NSUInteger headLength = MIN(head.range.length, unit.body.length);
            if (headLength) [unit.body addAttribute:NPBlockStyleAttribute value:@(unit.style) range:NSMakeRange(0, headLength)];
            if (index == next - 1) {
                NSMutableDictionary *attributes = [unit.endingAttributes mutableCopy];
                attributes[NPBlockStyleAttribute] = @(unit.style);
                unit.endingAttributes = attributes;
            }
        }
        [units addObject:unit];
        NSRange separatorRange = NSMakeRange(last.contentEnd, NSMaxRange(last.range) - last.contentEnd);
        [separators addObject:[document.string substringWithRange:separatorRange]];
        if (move && separatorRange.length) {
            unit.originalSeparator = [document attributedSubstringFromRange:separatorRange];
        }
        index = next;
    }

    NPTaskUnit *newTask = nil;
    if (inserting) {
        newTask = [[NPTaskUnit alloc] init];
        newTask.style = NPBlockTaskUnchecked;
        newTask.body = [[NSMutableAttributedString alloc] initWithString:@""];
        NSMutableDictionary *attributes = [@{NPBlockStyleAttribute: @(newTask.style)} mutableCopy];
        if (level) attributes[NPListLevelAttribute] = @(level);
        newTask.endingAttributes = attributes;
        [units addObject:newTask];
    }

    NSArray<NPTaskUnit *> *ordered = units;
    if (move) {
        ordered = MoveTaskUnit(units, targetParagraphLocation, move, edit == NPTaskListMoveAndSort);
        if (!ordered) return nil;
    }
    if (edit == NPTaskListToggleAndSort || edit == NPTaskListInsertUnchecked || edit == NPTaskListMoveAndSort) {
        NSMutableArray<NPTaskUnit *> *sorted = [NSMutableArray arrayWithCapacity:ordered.count];
        for (NPTaskUnit *unit in ordered) if (unit.style == NPBlockTaskUnchecked) [sorted addObject:unit];
        for (NPTaskUnit *unit in ordered) if (unit.style == NPBlockTaskChecked) [sorted addObject:unit];
        ordered = sorted;
    }

    if (newTask) {
        NSUInteger position = [ordered indexOfObjectIdenticalTo:newTask];
        NSString *separator = separators[position ? position - 1 : 0];
        [separators insertObject:separator.length ? separator : @"\n" atIndex:position];
    }

    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] initWithString:@""];
    NSUInteger originalStart = paragraphs[first].range.location;
    BOOL prefixEndsInCR = originalStart > 0 && [document.string characterAtIndex:originalStart - 1] == '\r';
    for (NSUInteger position = 0; position < ordered.count; position++) {
        NPTaskUnit *unit = ordered[position];
        unit.outputLocation = originalStart + result.length;
        if (updatedTaskLocation && unit.originalRange.location == targetParagraphLocation) {
            *updatedTaskLocation = unit.outputLocation;
        }
        if (move && position == 0 && prefixEndsInCR && [unit.body.string hasPrefix:@"\n"]) {
            // The first moved item can start with an empty parent line.
            NSDictionary *attributes = [unit.body attributesAtIndex:0 effectiveRange:NULL];
            [result appendAttributedString:[[NSAttributedString alloc] initWithString:@"\r" attributes:attributes]];
            unit.expandsLeadingLineBreak = YES;
        }
        [result appendAttributedString:unit.body];
        NSString *separator = separators[position];
        // Keep adjacent CR and LF separators from becoming a single paragraph break.
        if (newTask || move) {
            if ([separator hasPrefix:@"\n"] &&
                ([result.string hasSuffix:@"\r"] || (!result.length && prefixEndsInCR))) {
                separator = @"\r\n";
            } else if ([separator isEqualToString:@"\r"] && position + 1 < ordered.count &&
                       [ordered[position + 1].body.string hasPrefix:@"\n"]) {
                separator = @"\r\n";
            }
        }
        unit.outputSeparatorLength = separator.length;
        if ([unit.originalSeparator.string isEqualToString:separator]) {
            [result appendAttributedString:unit.originalSeparator];
        } else {
            NSDictionary *attributes = unit.originalSeparator ?
                [unit.originalSeparator attributesAtIndex:0 effectiveRange:NULL] : unit.endingAttributes;
            [result appendAttributedString:[[NSAttributedString alloc] initWithString:separator attributes:attributes]];
        }
    }
    NPTaskParagraph *lastParagraph = paragraphs[end - 1];
    *replacementRange = NSMakeRange(originalStart, NSMaxRange(lastParagraph.range) - originalStart);
    if (newTask) {
        *newSelection = NSMakeRange(newTask.outputLocation, 0);
    } else {
        NSUInteger outputEnd = originalStart + result.length;
        NSUInteger mappedStart = MappedPosition(selection.location, NO, units, document.length,
                                                NSMaxRange(*replacementRange), outputEnd);
        NSUInteger mappedEnd = selection.length ? MappedPosition(NSMaxRange(selection), YES, units, document.length,
                                                                   NSMaxRange(*replacementRange), outputEnd) : mappedStart;
        NSUInteger newLength = document.length - replacementRange->length + result.length;
        NSUInteger start = MIN(mappedStart, mappedEnd);
        *newSelection = NSMakeRange(MIN(start, newLength), MIN(MAX(mappedStart, mappedEnd) - start, newLength - MIN(start, newLength)));
    }

    if (end == paragraphs.count) {
        NPTaskUnit *lastUnit = ordered.lastObject;
        if (!lastUnit.outputSeparatorLength) {
            *newTrailingBlock = [[lastUnit.endingAttributes objectForKey:NPBlockStyleAttribute] unsignedIntegerValue];
            *newTrailingListLevel = [[lastUnit.endingAttributes objectForKey:NPListLevelAttribute] unsignedIntegerValue];
        }
    }
    return result;
}

NSAttributedString *NPTaskListByToggling(NSAttributedString *document, NPBlockStyle trailingBlock,
                                        NSUInteger trailingListLevel, NSRange selection,
                                        NSUInteger targetParagraphLocation, BOOL sortCompletedTasks,
                                        NSRange *replacementRange, NSRange *newSelection,
                                        NPBlockStyle *newTrailingBlock, NSUInteger *newTrailingListLevel,
                                        NSUInteger *toggledLocation) {
    NPTaskListEdit edit = sortCompletedTasks ? NPTaskListToggleAndSort : NPTaskListToggle;
    return EditTaskList(document, trailingBlock, trailingListLevel, selection, targetParagraphLocation, edit, NULL,
                        replacementRange, newSelection, newTrailingBlock, newTrailingListLevel, toggledLocation);
}

NSAttributedString *NPTaskListByInsertingUnchecked(NSAttributedString *document, NPBlockStyle trailingBlock,
                                                  NSUInteger trailingListLevel, NSUInteger targetParagraphLocation,
                                                  NSRange *replacementRange, NSRange *newSelection,
                                                  NPBlockStyle *newTrailingBlock, NSUInteger *newTrailingListLevel) {
    return EditTaskList(document, trailingBlock, trailingListLevel, NSMakeRange(targetParagraphLocation, 0),
                        targetParagraphLocation, NPTaskListInsertUnchecked, NULL,
                        replacementRange, newSelection, newTrailingBlock, newTrailingListLevel, NULL);
}

NSAttributedString *NPTaskListByMoving(NSAttributedString *document, NPBlockStyle trailingBlock,
                                      NSUInteger trailingListLevel, NSRange selection, NSUInteger sourceParagraphLocation,
                                      NSUInteger destinationParagraphLocation, BOOL insertAfter, BOOL sortCompletedTasks,
                                      NSRange *replacementRange, NSRange *newSelection, NPBlockStyle *newTrailingBlock,
                                      NSUInteger *newTrailingListLevel, NSUInteger *insertionLocation) {
    return NPTaskListByMovingWithLocation(document, trailingBlock, trailingListLevel, selection, sourceParagraphLocation,
                                          destinationParagraphLocation, insertAfter, sortCompletedTasks, replacementRange,
                                          newSelection, newTrailingBlock, newTrailingListLevel, insertionLocation, NULL);
}

NSAttributedString *NPTaskListByMovingWithLocation(NSAttributedString *document, NPBlockStyle trailingBlock,
                                                  NSUInteger trailingListLevel, NSRange selection, NSUInteger sourceParagraphLocation,
                                                  NSUInteger destinationParagraphLocation, BOOL insertAfter, BOOL sortCompletedTasks,
                                                  NSRange *replacementRange, NSRange *newSelection, NPBlockStyle *newTrailingBlock,
                                                  NSUInteger *newTrailingListLevel, NSUInteger *insertionLocation, NSUInteger *movedLocation) {
    NPTaskMove move = {destinationParagraphLocation, insertAfter, NSNotFound};
    NPTaskListEdit edit = sortCompletedTasks ? NPTaskListMoveAndSort : NPTaskListMove;
    NSAttributedString *result = EditTaskList(document, trailingBlock, trailingListLevel, selection, sourceParagraphLocation,
                                              edit, &move, replacementRange, newSelection, newTrailingBlock, newTrailingListLevel,
                                              movedLocation);
    if (insertionLocation) *insertionLocation = move.insertionLocation;
    return result;
}

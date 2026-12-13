//
//  CVWeekdayTableViewCell.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVWeekdayTableViewCell.h"
#import "CVCalendarItemShape.h"
#import "UIView+Nibs.h"
#import "NSDate+ViewHelpers.h"
#import "colors.h"
#import "dimensions.h"
#import "geometry.h"


#define NUM_LABELS 25
#define TAG_OFFSET 99

// how much of a short event's block must stay uncovered for its title to read
static CGFloat const kMinVisibleTitleHeight = 8.0f;


@implementation CVWeekdayTableViewCell


- (void)setDate:(NSDate *)newDate 
{
    _date = newDate;
    
    _weekdayTitleLabel.text = [[_date stringWithTitleOfCurrentWeekDayAbbreviated:YES] uppercaseString];
    _monthDayTitleLabel.text = [NSString stringWithFormat:@"%lu", (unsigned long)[_date mt_dayOfMonth]];
    _redBarView.alpha = 1;
    
    _squaresView.date = newDate;
    _allDaySquaresView.date = newDate;
    
    // Set both cases: the XIB's fixed light gray stayed light in dark mode, and a
    // reused cell kept today's background.
    BOOL isToday = [_date mt_isWithinSameDay:[NSDate date]];
    UIColor *gridColor = isToday ? calBackgroundColor() : calSeparatorColor();
    _allDaySquaresView.backgroundColor = gridColor;
    _squaresView.backgroundColor = gridColor;
    if (isToday) {
        _redBarView.alpha = 0.7f;
    }
}

- (void)awakeFromNib
{
	[super awakeFromNib];
    _squaresView.delegate = self;
    _allDaySquaresView.delegate = self;
    // The "today" indicator bar is a hardcoded red in the XIB; follow the theme.
    _redBarView.backgroundColor = calThemeColor();
    // The weekday name was a hardcoded dark red, which barely reads on the bar.
    _weekdayTitleLabel.textColor    = [calThemeForegroundColor() colorWithAlphaComponent:0.8];
    _monthDayTitleLabel.textColor   = calThemeForegroundColor();
}

//- (void)didMoveToWindow
//{

//}

- (void)layoutSubviews
{
	[super layoutSubviews];

	// Ensure contentView fills the cell bounds (needed when cell has rotation transform)
	self.contentView.frame = self.bounds;

	// In landscape (rotated) mode, width > height. The cell is rotated +90° so the
	// y-axis in cell coordinates becomes the visual x-axis. Layout is always vertical
	// in cell coordinates, the rotation handles making it appear horizontal.
	BOOL isRotated = self.bounds.size.width > self.bounds.size.height;

	CGFloat redBarHeight = _redBarView.frame.size.height;
	CGFloat availableHeight = self.bounds.size.height - redBarHeight;

	CGFloat allDayHeight;
	if (isRotated) {
		// In rotated mode, we have limited height (e.g., 65px - 24px = 41px)
		// Give all-day a fixed reasonable size, rest goes to timed events
		allDayHeight = MIN(ALL_DAY_EVENT_ROW_HEIGHT, availableHeight / 3.0f);
	} else {
		// In normal mode, divide space into rows
		allDayHeight = round(availableHeight / (float)NUM_LABELS);
	}

	CGRect f = _allDaySquaresView.frame;
	f.origin.x		= 0;
	f.origin.y		= round(redBarHeight);
	f.size.width	= self.bounds.size.width;
	f.size.height	= allDayHeight;
	_allDaySquaresView.frame = f;

	f = _squaresView.frame;
	f.origin.x		= 0;
	f.origin.y		= round(redBarHeight + allDayHeight);
	f.size.width	= self.bounds.size.width;
	f.size.height	= round(self.bounds.size.height - f.origin.y);
	_squaresView.frame = f;
}


#pragma mark - Methods

- (void)drawEventSquares 
{
    
    // date can't be null
    if (!_date) return;
    
    // copy the date so that its copied into the operation and not tied to the ivar
    NSDate *dateCopy = [_date copy];

    // A short event is still drawn tall enough to hold its title, so for overlap
    // purposes it lasts until enough of that block has passed to read the title
    // (kMinVisibleTitleHeight); otherwise the next event would be drawn on top of it.
    CGSize squaresSize      = _squaresView.bounds.size;
    CGFloat timeDimension   = MAX(squaresSize.width, squaresSize.height);
    NSInteger nightHours    = PREFS.dayStartHour;
    
    
    [MTq def:^{
        
        // if this cell doesn't event represent day week anymore, then abort
        if (![dateCopy isEqualToDate:self.date]) return;

        // if this isn't even on the screen anymore, cancel it
        if (!self.window) return;

        // get date range
        NSDate *startOfDay = [dateCopy mt_startOfCurrentDay];
        NSDate *endOfDay = [dateCopy mt_endOfCurrentDay];
        
        
        
        // grab all the events we need
        NSMutableArray *weekEvents = [NSMutableArray arrayWithArray:[EKEventStore eventsFromDate:startOfDay
                                                                                          toDate:endOfDay
                                                                              forActiveCalendars:YES]];  
        
        // sort the events in chrono order
        [weekEvents sortUsingComparator:(NSComparator)^(id obj1, id obj2){
            EKEvent *e1 = obj1;
            EKEvent *e2 = obj2;
            if (e1.isAllDay && e2.isAllDay) {
                return [e1.title localizedCaseInsensitiveCompare:e2.title];
            }
            return [e1 compareStartDateWithEvent:e2];
        }];
        
        NSMutableArray *chainedEvents                   = [NSMutableArray new];       // a collection of events that are chained together by any occurence of simultaneous overlap
        NSMutableArray *concurrentEvents                = [NSMutableArray new];       // a collection of events that occur simultaneously
        NSMutableArray *eventsToRemoveFromConcurrent    = [NSMutableArray new];
        NSMutableArray *eventSquareModels               = [NSMutableArray new];
        NSMapTable *visualEndSecondsByShape             = [NSMapTable mapTableWithKeyOptions:(NSPointerFunctionsStrongMemory | NSPointerFunctionsObjectPointerPersonality)
                                                                                valueOptions:NSPointerFunctionsStrongMemory];
        for (EKEvent *event in weekEvents) {
            
            CVCalendarItemShape *eventSquareModel    = [CVCalendarItemShape new];
            eventSquareModel.calendarItem           = event;
            eventSquareModel.startSeconds           = [event.startingDate timeIntervalSinceDate:startOfDay];
            eventSquareModel.endSeconds             = [event.endingDate timeIntervalSinceDate:startOfDay];

            NSInteger visualEndSeconds = eventSquareModel.endSeconds;
            if (timeDimension > 0) {
                CGFloat startFraction   = CVWeekAxisFractionForSeconds(MAX(0, eventSquareModel.startSeconds), nightHours);
                CGFloat minEndFraction  = startFraction + (kMinVisibleTitleHeight / timeDimension);
                visualEndSeconds        = MAX(visualEndSeconds, (NSInteger)CVWeekAxisSecondsForFraction(minEndFraction, nightHours));
            }
            [visualEndSecondsByShape setObject:@(visualEndSeconds) forKey:eventSquareModel];

            if (![event spansEntireDayOfDate:startOfDay]) {
                
                // if any concurrent events end before this one starts, it is no longer concurrent
                for (CVCalendarItemShape *e in concurrentEvents) {
                    if ([[visualEndSecondsByShape objectForKey:e] integerValue] <= eventSquareModel.startSeconds) {
                        [eventsToRemoveFromConcurrent addObject:e];
                    }
                }
                
                for (CVCalendarItemShape *e in eventsToRemoveFromConcurrent) {
                    [concurrentEvents removeObject:e];
                }
                [eventsToRemoveFromConcurrent removeAllObjects];
                
                
                // chained events array is only emptied if there are no concurrent events
                if (concurrentEvents.count == 0) {
                    [chainedEvents removeAllObjects];
                }
                
                // loop n^2 to make sure that any offset checked before an increment was not missed
                eventSquareModel.offset = 0;
                for (NSInteger i=0; i < concurrentEvents.count; i++) {
                    for (CVCalendarItemShape *ie in concurrentEvents) {
                        if ( ie.offset == eventSquareModel.offset ) {
                            eventSquareModel.offset++;
                        }
                    }
                }
                
                // add the event to both sets because it's either a continuation or a start of a chain
                [chainedEvents addObject:eventSquareModel];
                [concurrentEvents addObject:eventSquareModel];
                
                // change the overlap count of all chained events to the max overlap count (so they are all the same width)
                NSInteger maxOverlaps = 0;
                for (CVCalendarItemShape *e in chainedEvents) {
                    if (e.overlaps < concurrentEvents.count) {
                        e.overlaps = concurrentEvents.count;
                    }
                    
                    if (e.overlaps > maxOverlaps) {
                        maxOverlaps = e.overlaps;
                    }
                }
                
                if (maxOverlaps > eventSquareModel.overlaps) {
                    eventSquareModel.overlaps = maxOverlaps;
                }
            }
            
            [eventSquareModels addObject:eventSquareModel];
        }
        

        NSMutableArray *allDayEventSquares = [NSMutableArray array];
        NSMutableArray *eventSquares = [NSMutableArray array];
        
        for (CVCalendarItemShape *square in eventSquareModels) {
            EKEvent *event = (EKEvent *)square.calendarItem;
            if ([event.startingDate mt_isOnOrBefore:startOfDay] && [event.endingDate mt_isOnOrAfter:endOfDay]) {
                [allDayEventSquares addObject:square];
            }
            else {
                [eventSquares addObject:square];
            }
        }

        [MTq main:^{
            self->_allDaySquaresView.squares = allDayEventSquares;
            self->_squaresView.squares = eventSquares;
        }];
    }];
}




#pragma mark - IBActions

- (IBAction)headerBarWasTapped:(id)sender 
{
    [_delegate weekdayCellHeaderWasTapped:self];
}




#pragma mark - CVEventSquaresViewDelegate

- (void)squaresView:(CVEventSquaresView *)view wasLongPressedAtDate:(NSDate *)datePressed allDay:(BOOL)allDay withPlaceholder:(UIView *)placeholder 
{
    [_delegate weekdayCell:self wasLongPressedAtDate:datePressed allDay:allDay withPlaceholder:placeholder];
}

- (void)squaresView:(CVEventSquaresView *)view wasPressedOnEvent:(EKEvent *)event withPlaceholder:(UIView *)placeholder 
{
    [_delegate weekdayCell:self wasPressedOnEvent:event withPlaceholder:placeholder];
}



#pragma mark - CVAllDayEventSquaresViewDelegate

- (void)allDaySquaresView:(CVAllDayEventSquaresView *)view wasLongPressedAtDate:(NSDate *)datePressed allDay:(BOOL)allDay withPlaceholder:(UIView *)placeholder 
{
    [_delegate weekdayCell:self wasLongPressedAtDate:datePressed allDay:allDay withPlaceholder:placeholder];
}

- (void)allDaySquaresView:(CVAllDayEventSquaresView *)view wasPressedOnEvent:(id)event withPlaceholder:(UIView *)placeholder 
{
    [_delegate weekdayCell:self wasPressedOnEvent:event withPlaceholder:placeholder];
}




@end

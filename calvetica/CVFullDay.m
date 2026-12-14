//
//  CVEventsFullDayTableViewController.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVFullDay.h"
#import "CVCalendarItemCellModel.h"
#import "CVRootTableViewController_Protected.h"
#import "CVReminderCell.h"


static CGFloat const kAllDayBarHeight = 26.0f;


@interface CVFullDay ()
// A one-line summary of the day's all-day items, pinned to the top of the table
// once their rows have scrolled out of view (the view opens scrolled down to the
// current hour or the first event, which is always past them).
@property (nonatomic, strong) UIControl   *allDayBar;
@property (nonatomic, strong) UILabel     *allDayBarLabel;
@property (nonatomic, strong) UIView      *allDayBarLine;
@property (nonatomic, assign) NSInteger   allDayRowCount;
@end


@implementation CVFullDay

- (void)dealloc
{
    // The bar lives in the shared table view. This controller can be released off
    // the main thread (by an EventKit completion block): remove it on the main one.
    UIView *allDayBar = _allDayBar;
    if (!allDayBar) return;
    if ([NSThread isMainThread]) {
        [allDayBar removeFromSuperview];
    }
    else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [allDayBar removeFromSuperview];
        });
    }
}

#pragma mark - Public

- (void)reloadTableViewWithCompletion:(void (^)(void))completion
{
    [super reloadTableViewWithCompletion:completion];
    
    // date can't be null
    if (!self.selectedDate) return;

    // copy the date so that its copied into the operation and not tied to the ivar
    NSDate *dateCopy = [self.selectedDate copy];

    void (^processCalendarItems)(NSMutableArray *, NSMutableArray *) = ^(NSMutableArray *calendarItems, NSMutableArray *hours) {
        // sort the events backwards
        [calendarItems sortUsingComparator:^NSComparisonResult(EKCalendarItem *e1, EKCalendarItem *e2) {
            return [e1.mys_date compare:e2.mys_date] == NSOrderedAscending ? NSOrderedDescending : NSOrderedAscending;
        }];

        // zipper them together
        NSMutableArray *tempArray = [NSMutableArray array];

        for (;;) {

            // grab next objects
            EKCalendarItem *calendarItem    = [calendarItems lastObject];
            NSDate *hour                    = [hours lastObject];

            // create data holder
            CVCalendarItemCellModel *cellModel = [[CVCalendarItemCellModel alloc] init];


            // if the event is all day, doesn't need to be compared with an hour
            if (calendarItem && calendarItem.mys_isAllDay) {
                cellModel.calendarItem  = calendarItem;
                cellModel.date          = calendarItem.mys_date;
                cellModel.isAllDay      = YES;
                [calendarItems removeLastObject];

                // because it's an all day event, we want it at the beginning of the array
                [tempArray insertObject:cellModel atIndex:0];
                continue;


                // if event started before date
            } else if (calendarItem && ![calendarItem.mys_date mt_isWithinSameDay:dateCopy]) {

                // if it spans the whole day, make it an all day event
                if (calendarItem.isEvent && [(EKEvent *)calendarItem spansEntireDayOfDate:dateCopy]) {
                    cellModel.calendarItem  = calendarItem;
                    cellModel.date          = calendarItem.mys_date;
                    cellModel.isAllDay      = YES;

                    // because it's an all day event, we want it at the beginning of the array
                    [tempArray insertObject:cellModel atIndex:0];
                }

                // if it ends today but started on a previous day show it at the beginning
                // with a start time of "..."
                else {
                    cellModel.calendarItem  = calendarItem;
                    cellModel.date          = nil;
                    cellModel.isAllDay      = NO;

                    // because it started before today, we want it at the beginning of the array
                    [tempArray insertObject:cellModel atIndex:0];
                }

                [calendarItems removeLastObject];
                continue;


                // add the one that occurs first (or exists at all) to the table next.
            } else if (hour && calendarItem) {

                NSTimeInterval difference = [hour timeIntervalSinceDate:calendarItem.mys_date];

                // they both occur at the same time
                if (difference == 0) {
                    cellModel.calendarItem  = calendarItem;
                    cellModel.date          = calendarItem.mys_date;
                    cellModel.isAllDay      = NO;
                    [calendarItems removeLastObject];
                    [hours removeLastObject];

                    // the event happens before the hour
                } else if (difference > 0) {
                    cellModel.calendarItem  = calendarItem;
                    cellModel.date          = calendarItem.mys_date;
                    cellModel.isAllDay      = NO;
                    [calendarItems removeLastObject];

                    // the hour happens before the event
                } else {
                    cellModel.date      = hour;
                    cellModel.isAllDay  = NO;
                    [hours removeLastObject];
                }


                // if there are no more events
            } else if (hour) {
                cellModel.date      = hour;
                cellModel.isAllDay  = NO;
                [hours removeLastObject];


                // if there are no more hours
            } else if (calendarItem) {
                cellModel.calendarItem  = calendarItem;
                cellModel.date          = calendarItem.mys_date;
                cellModel.isAllDay      = NO;
                [calendarItems removeLastObject];


                // nothing left, we're done
            } else {
                break;
            }

            [tempArray addObject:cellModel];
        }
        
        // sort the data holders so that all day events are first, then events that started
        // previously, then events that start today. Empty hour slots sort by their hour
        // among the timed events. The order has to be consistent: a continued event has
        // no date, and comparing a nil date answers "same" whatever the other one is.
        NSInteger (^rank)(CVCalendarItemCellModel *) = ^NSInteger(CVCalendarItemCellModel *model) {
            if (model.isAllDay) return 0;
            if (!model.date) return 1;
            return 2;
        };
        [tempArray sortUsingComparator:^NSComparisonResult(CVCalendarItemCellModel *model1,
                                                           CVCalendarItemCellModel *model2)
         {
             NSInteger rank1 = rank(model1);
             NSInteger rank2 = rank(model2);
             if (rank1 != rank2) {
                 return rank1 < rank2 ? NSOrderedAscending : NSOrderedDescending;
             }
             if (rank1 == 2) {
                 NSComparisonResult byDate = [model1.date compare:model2.date];
                 if (byDate != NSOrderedSame) return byDate;
             }
             if (model1.calendarItem && model2.calendarItem) {
                 return [model1.calendarItem compareWithCalendarItem:model2.calendarItem];
             }
             // an empty slot goes after an event at the same hour
             if (model1.calendarItem) return NSOrderedAscending;
             if (model2.calendarItem) return NSOrderedDescending;
             return NSOrderedSame;
         }];

        // update the table with our new event or cell
        [MTq main:^{
            // Only update if we're still the active controller for this tableView
            if (self.tableView.dataSource != self) return;

            // replace the old data holder array with the one we just generated
            self.cellModelArray = [tempArray mutableCopy];

            [self calculateDurationBars];

            [self.tableView reloadData];
            [self updateAllDayBar];

            if (completion) completion();
        }];
    };


    [MTq def:^{

        NSDate *startDate   = dateCopy;
        NSDate *endDate     = [dateCopy mt_endOfCurrentDay];
        BOOL isToday        = [dateCopy mt_isWithinSameDay:[NSDate date]];

        NSMutableArray *hours = [NSMutableArray array];

        // create a date for every hour if agenda view is off
        for (int i = 23; i >= 0; i--) {
            [hours addObject:[NSDate mt_dateFromYear:[startDate mt_year]
                                               month:[startDate mt_monthOfYear]
                                                 day:[startDate mt_dayOfMonth]
                                                hour:i
                                              minute:0]];
        }



        // fetch the events
        NSMutableArray *calendarItems = [[EKEventStore eventsFromDate:startDate
                                                               toDate:endDate
                                                   forActiveCalendars:YES] mutableCopy];


        if (PREFS.remindersEnabled) {
            // if reminders are cached, just do one completion call. Otherwise do two, one when events are done
            // and another when remindrs are done.
            [[EKEventStore sharedStore] remindersFromDate:startDate
                                                   toDate:endDate
                                                calendars:nil
                                                  options:0
                                               completion:^(NSArray *reminders)
             {
                 reminders = [reminders filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(EKReminder *reminder, NSDictionary *bindings) {
                     return !reminder.cv_isFloating || isToday;
                 }]];
                 [calendarItems addObjectsFromArray:reminders];
                 processCalendarItems(calendarItems, hours);
             }];
        }
        else {
            processCalendarItems(calendarItems, hours);
        }
    }];
}


- (void)scrollToCurrentHourAnimated:(BOOL)animated
{
    // scroll to current hour
    NSInteger currentHour = [[NSDate date] mt_hourOfDay];
    for (NSInteger i = 0; i < self.cellModelArray.count; i++) {
        CVCalendarItemCellModel *holder = [self.cellModelArray objectAtIndex:i];
        NSIndexPath *indexPath = [NSIndexPath indexPathForRow:i inSection:0];
        if ([holder.date mt_hourOfDay] == currentHour &&
            [self.tableView numberOfSections] > indexPath.section &&
            [self.tableView numberOfRowsInSection:indexPath.section] > indexPath.row)
        {
            [self scrollRowToTop:i animated:animated];
            break;
        }
    }
}

- (void)scrollToDate:(NSDate *)date animated:(BOOL)animated
{
    // today opens at the current hour instead (see scrollToCurrentHourAnimated:)
    if ([date mt_isWithinSameDay:[NSDate date]]) return;

    // Any other day opens at its first timed item, or at the start of the working
    // day when it has none, rather than at a screen of empty hours after midnight.
    NSInteger targetRow     = NSNotFound;
    NSInteger startHourRow  = NSNotFound;
    for (NSInteger i = 0; i < self.cellModelArray.count; i++) {
        CVCalendarItemCellModel *model = [self.cellModelArray objectAtIndex:i];
        if (model.isAllDay || !model.date) continue;

        if (model.calendarItem) {
            targetRow = i;
            // keep the hour row above an off-the-hour item in view
            if (i > 0 && ![model.date mt_isStartOfAnHour]) {
                CVCalendarItemCellModel *previous = [self.cellModelArray objectAtIndex:i - 1];
                if (!previous.calendarItem && previous.date) {
                    targetRow = i - 1;
                }
            }
            break;
        }

        if (startHourRow == NSNotFound && [model.date mt_hourOfDay] >= PREFS.dayStartHour) {
            startHourRow = i;
        }
    }
    if (targetRow == NSNotFound) {
        targetRow = startHourRow;
    }

    if (targetRow != NSNotFound &&
        [self.tableView numberOfSections] > 0 &&
        [self.tableView numberOfRowsInSection:0] > targetRow)
    {
        [self scrollRowToTop:targetRow animated:animated];
    }
}

// Scrolls a row to the top of the table, just under the all-day bar when the day has one.
- (void)scrollRowToTop:(NSInteger)row animated:(BOOL)animated
{
    UITableView *tableView  = self.tableView;
    CGFloat barHeight       = (self.allDayRowCount > 0 && row >= self.allDayRowCount ?
                               round(kAllDayBarHeight * CVFontScale()) : 0);
    // the top inset is covered by the week number label, when that is shown
    CGFloat topInset        = tableView.contentInset.top;
    CGFloat rowTop          = [tableView rectForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]].origin.y;
    CGFloat maxOffset       = MAX(-topInset, tableView.contentSize.height + tableView.contentInset.bottom - tableView.bounds.size.height);
    CGFloat offset          = MAX(-topInset, MIN(maxOffset, rowTop - barHeight - topInset));
    [tableView setContentOffset:CGPointMake(0, offset) animated:animated];
}

- (void)removeCalendarItem:(EKCalendarItem *)calendarItem
{
    for (CVCalendarItemCellModel *model in [self.cellModelArray copy]) {
        if ([model.calendarItem isEqualToCalendarItem:calendarItem]) {
            if (![model.date mt_isStartOfAnHour] || calendarItem.mys_isAllDay) {
                [self.cellModelArray removeObject:model];
            }
            else {
                model.calendarItem = nil;
            }
            break;
        }
    }
}





#pragma mark - DELEGATE table view

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section 
{
    return self.cellModelArray.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath 
{  
    CVCalendarItemCellModel *model = [self cellModelAtIndex:indexPath.row];

    if (!model.calendarItem.isReminder) {
        CVEventCell *cell   = [CVEventCell cellForTableView:tableView];
        cell.isEmpty                        = NO;
        cell.event                          = (EKEvent *)model.calendarItem;
        cell.date                           = model.date;
        cell.isAllDay                       = model.isAllDay;
        cell.durationBarPercent             = model.durationBarPercent;
        cell.secondaryDurationBarPercent    = model.secondaryDurationBarPercent;
        cell.durationBarColor               = model.durationBarColor;
        cell.secondaryDurationBarColor      = model.secondaryDurationBarColor;
        cell.delegate                       = self;
        [cell resetAccessoryButton];

        return cell;
    }
    else {
        EKReminder *reminder = (EKReminder *)model.calendarItem;
        CVReminderCell *cell = [CVReminderCell cellForTableView:tableView];

        if (reminder.completed && reminder.title) {
            NSAttributedString *attributedTitle =
            [[NSAttributedString alloc] initWithString:reminder.title
                                            attributes:@{ NSStrikethroughStyleAttributeName: @(YES) }];
            cell.titleLabel.attributedText = attributedTitle;
        }
        else {
            cell.titleLabel.text = reminder.title;
        }


        if (reminder.cv_isAllDay) {
            cell.timeLabel.hidden   = YES;
            cell.AMPMLabel.hidden   = YES;
            cell.allDayLabel.hidden = NO;
        }
        else {
            cell.timeLabel.hidden   = NO;
            cell.AMPMLabel.hidden   = NO;
            cell.allDayLabel.hidden = YES;

            NSDate *startDate = [reminder dateRelativeToDate:self.selectedDate];

            if (PREFS.twentyFourHourFormat) {
                cell.timeLabel.text = [startDate mt_stringFromDateWithFormat:@"H:mm" localized:NO];
            }
            else {
                cell.timeLabel.text = [startDate mt_stringFromDateWithFormat:@"h:mm" localized:NO];
            }

            if (PREFS.twentyFourHourFormat) {
                cell.AMPMLabel.hidden   = YES;
            }
            else {
                cell.AMPMLabel.hidden   = NO;
                cell.AMPMLabel.text     = [[startDate mt_stringFromDateWithAMPMSymbol] lowercaseString];
            }

            if (![startDate mt_isStartOfAnHour]) {
                cell.AMPMLabel.alpha    = 0.8f;
                cell.titleLabel.alpha   = 0.8f;
            }
            else {
                cell.AMPMLabel.alpha    = 1;
                cell.titleLabel.alpha   = 1;
            }

        }

        UIColor *calendarColor      = reminder.calendar.customColor;
        cell.coloredDotView.color   = calendarColor;
        cell.coloredDotView.shape   = CVColoredShapeCheck;
        cell.backgroundColor        = [calendarColor colorWithAlphaComponent:0.1];

        return cell;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    CGFloat scale = CVFontScale();
    CVCalendarItemCellModel *model = [self cellModelAtIndex:indexPath.row];
    if (model.calendarItem.isReminder) {
        return CVRootTableViewReminderRowHeight * scale;
    }
    return CVRootTableViewEventRowHeight * scale;
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath
{
    CVCalendarItemCellModel *model = [self cellModelAtIndex:indexPath.row];

    if (!model.calendarItem.isReminder) {
        [(CVEventCell *)cell drawDurationBarAnimated:NO];
    }

    BOOL isBeforeWorkingHours   = [model.date mt_hourOfDay] < PREFS.dayStartHour;
    BOOL isAfterWorkingHours    = [model.date mt_hourOfDay] >= PREFS.dayEndHour;
    BOOL isOutsideWorkingHours  = isBeforeWorkingHours || isAfterWorkingHours;
    BOOL isAllDay               = model.isAllDay;
    BOOL isAnHour               = model.calendarItem == nil;
    BOOL isAnEvent              = model.calendarItem.isEvent;
    BOOL isEligibleCell         = isAnHour || isAnEvent;

    // if its just an hour
    if (isEligibleCell && (isOutsideWorkingHours || isAllDay)) {
        cell.backgroundColor = calGridLineColor();
    }
    else if (isEligibleCell) {
        cell.backgroundColor = calBackgroundColor();
    }
}




- (void)scrollViewDidScroll:(UIScrollView *)scrollView
{
    [self layoutAllDayBar];
}

- (void)updateAppearanceForTraitChange
{
    [super updateAppearanceForTraitChange];
    [self updateAllDayBar];
}




#pragma mark - Private

- (void)updateAllDayBar
{
    UITableView *tableView = self.tableView;
    if (!tableView || tableView.delegate != self) return;

    // the all-day rows lead the list
    NSMutableArray *allDayItems = [NSMutableArray array];
    NSInteger allDayRowCount = 0;
    for (CVCalendarItemCellModel *model in self.cellModelArray) {
        if (!model.isAllDay) break;
        allDayRowCount++;
        if (model.calendarItem) [allDayItems addObject:model.calendarItem];
    }
    self.allDayRowCount = allDayRowCount;

    if (allDayItems.count == 0) {
        self.allDayBar.hidden = YES;
        return;
    }

    if (!self.allDayBar) {
        self.allDayBar                      = [UIControl new];
        self.allDayBar.tag                  = CVRootTableViewOverlayTag;
        self.allDayBar.layer.zPosition      = 10;
        [self.allDayBar addTarget:self action:@selector(allDayBarWasTapped:) forControlEvents:UIControlEventTouchUpInside];

        self.allDayBarLabel                 = [UILabel new];
        self.allDayBarLabel.lineBreakMode   = NSLineBreakByTruncatingTail;
        [self.allDayBar addSubview:self.allDayBarLabel];

        self.allDayBarLine                  = [UIView new];
        [self.allDayBar addSubview:self.allDayBarLine];
    }
    if (self.allDayBar.superview != tableView) {
        [tableView addSubview:self.allDayBar];
    }

    self.allDayBar.backgroundColor      = calSecondaryBackground();
    self.allDayBarLine.backgroundColor  = calGridLineColor();

    CGFloat scale = CVFontScale();
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
                                       initWithString:[NSLocalizedString(@"All day", @"Label for all-day items") uppercaseString]
                                       attributes:@{ NSFontAttributeName : [UIFont systemFontOfSize:10 * scale weight:UIFontWeightMedium],
                                                     NSForegroundColorAttributeName : calThemeColor() }];
    NSMutableArray *titles = [NSMutableArray array];
    for (EKCalendarItem *item in allDayItems) {
        NSString *title = [item mys_title] ?: @"";
        [titles addObject:title];
        [text appendAttributedString:[[NSAttributedString alloc]
                                      initWithString:@"   \u25CF "
                                      attributes:@{ NSFontAttributeName : [UIFont systemFontOfSize:9 * scale],
                                                    NSForegroundColorAttributeName : ([item.calendar customColor] ?: calTextColor()) }]];
        [text appendAttributedString:[[NSAttributedString alloc]
                                      initWithString:title
                                      attributes:@{ NSFontAttributeName : [UIFont systemFontOfSize:12 * scale],
                                                    NSForegroundColorAttributeName : calTextColor() }]];
    }
    self.allDayBarLabel.attributedText  = text;
    self.allDayBar.isAccessibilityElement = YES;
    self.allDayBar.accessibilityTraits  = UIAccessibilityTraitButton;
    self.allDayBar.accessibilityLabel   = [NSString stringWithFormat:@"%@: %@",
                                           NSLocalizedString(@"All day", @"Label for all-day items"),
                                           [titles componentsJoinedByString:@", "]];

    [self layoutAllDayBar];
}

- (void)layoutAllDayBar
{
    UITableView *tableView = self.tableView;
    if (!self.allDayBar || self.allDayBar.superview != tableView) return;

    if (self.allDayRowCount == 0 ||
        [tableView numberOfSections] == 0 ||
        [tableView numberOfRowsInSection:0] < self.allDayRowCount)
    {
        self.allDayBar.hidden = YES;
        return;
    }

    CGFloat height          = round(kAllDayBarHeight * CVFontScale());
    CGFloat top             = tableView.contentOffset.y + tableView.contentInset.top;
    NSIndexPath *lastAllDay = [NSIndexPath indexPathForRow:self.allDayRowCount - 1 inSection:0];
    CGFloat allDayBottom    = CGRectGetMaxY([tableView rectForRowAtIndexPath:lastAllDay]);

    // only once the rows themselves are (all but) gone
    self.allDayBar.hidden       = (top <= allDayBottom - height);
    self.allDayBar.frame        = CGRectMake(0, top, tableView.bounds.size.width, height);
    self.allDayBarLabel.frame   = CGRectMake(12, 0, self.allDayBar.width - 24, height);
    self.allDayBarLine.frame    = CGRectMake(0, height - 0.5f, self.allDayBar.width, 0.5f);
}

- (void)allDayBarWasTapped:(id)sender
{
    [self.tableView setContentOffset:CGPointZero animated:YES];
}

- (void)calculateDurationBars
{
	UIColor *primaryBarColor = patentedClear;
	UIColor *secondaryBarColor = patentedClear;

	NSInteger primarySecondsLeft = 0;
	NSInteger secondarySecondsLeft = 0;

	for (CVCalendarItemCellModel *c in self.cellModelArray) {

        if (c.calendarItem.isReminder) {
            c.durationBarPercent            = 1;
            c.durationBarColor              = primaryBarColor;
            c.secondaryDurationBarPercent   = 1;
            c.secondaryDurationBarColor     = secondaryBarColor;
            continue;
        }

		// all day events just clobber the usefulness of the duration bar, so we ignore them.
		if (c.isAllDay) continue;


		// figure out if this event should show a duration bar
		BOOL shouldShowDurationBar = (PREFS.showDurationOnReadOnlyEvents ||
                                      c.calendarItem.calendar.allowsContentModifications ||
                                      c.calendarItem.calendar.type == EKCalendarTypeExchange);

		if (c.calendarItem != nil && shouldShowDurationBar) {

			if (primarySecondsLeft == 0) {
                if (c.calendarItem.isEvent) {
                    EKEvent *event = (EKEvent *)c.calendarItem;
                    primarySecondsLeft = [event durationForDate:self.selectedDate];
                }
				primaryBarColor = [c.calendarItem.calendar customColor];
			}

			else if (secondarySecondsLeft == 0) {
                if (c.calendarItem.isEvent) {
                    EKEvent *event = (EKEvent *)c.calendarItem;
                    secondarySecondsLeft = [event durationForDate:self.selectedDate];
                }
				secondaryBarColor = [c.calendarItem.calendar customColor];
			}
		}

        c.durationBarColor = primaryBarColor;
		c.secondaryDurationBarColor = secondaryBarColor;



		NSInteger cellIndex = [self.cellModelArray indexOfObject:c];
		NSTimeInterval cellDuration = 60*60;

		if (cellIndex < [self.cellModelArray count] - 1) {
			CVCalendarItemCellModel *cplus1 = self.cellModelArray[cellIndex + 1];
			cellDuration = c.date ? [cplus1.date timeIntervalSinceDate:c.date] : 0;
		}



		if (cellDuration == 0) {
            c.durationBarPercent = 1;
			c.secondaryDurationBarPercent = 1;

		}

		else {

			if (cellDuration > primarySecondsLeft) {
            	c.durationBarPercent = ( primarySecondsLeft / cellDuration );
				primarySecondsLeft = 0;
			}
			else {
				c.durationBarPercent = 1;
				primarySecondsLeft -= cellDuration;
			}

			if (cellDuration > secondarySecondsLeft) {
            	c.secondaryDurationBarPercent = ( secondarySecondsLeft / cellDuration );
				secondarySecondsLeft = 0;
			}
			else {
				c.secondaryDurationBarPercent = 1;
				secondarySecondsLeft -= cellDuration;
			}

		}
	}
}


@end

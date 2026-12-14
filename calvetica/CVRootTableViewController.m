//
//  CVRootTableViewController.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVRootTableViewController.h"
#import "CVRootTableViewController_Protected.h"
#import "CVCalendarItemCellModel.h"
#import "CVReminderCell.h"


@implementation CVRootTableViewController

- (void)dealloc
{
    // The table view's delegate and dataSource are weak, so they clear themselves;
    // this only makes it explicit. A controller can be released off the main thread
    // (by an EventKit completion block), and the table view is only touched on it.
    if (![NSThread isMainThread]) return;

    // Only nil out if we're still the active delegate/dataSource
    // to avoid clobbering the new controller's assignment
    if (_tableView.delegate == self) {
        _tableView.delegate = nil;
    }
    if (_tableView.dataSource == self) {
        _tableView.dataSource = nil;
    }
}

- (BOOL)shouldAutorotate
{
    return NO;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations
{
    return UIInterfaceOrientationMaskPortrait;
}



#pragma mark - Public

- (void)setTableView:(UITableView *)newTableView
{
    // the table view is shared: clear out what the previous controller floated over it
    for (UIView *subview in [newTableView.subviews copy]) {
        if (subview.tag == CVRootTableViewOverlayTag) [subview removeFromSuperview];
    }

    _tableView                  = newTableView;
    _tableView.delegate         = self;
    _tableView.dataSource       = self;
    _tableView.separatorColor   = calBackgroundColor();
    _tableView.backgroundColor  = calBackgroundColor();
    _tableView.separatorStyle   = UITableViewCellSeparatorStyleSingleLine;
    _tableView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    if (@available(iOS 15.0, *)) {
        _tableView.sectionHeaderTopPadding = 0;
    }
}

- (void)reloadTableViewWithCompletion:(void (^)(void))completion
{
    _tableView.delegate     = self;
    _tableView.dataSource   = self;
}

- (void)scrollToCurrentHourAnimated:(BOOL)animated
{

}

- (void)scrollToDate:(NSDate *)date animated:(BOOL)animated
{

}

- (void)removeCalendarItem:(EKCalendarItem *)calendarItem
{

}

- (void)updateAppearanceForTraitChange
{
    // Subclasses can override to update additional UI elements
}







#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section 
{
    return 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath 
{
    return nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    CVCalendarItemCellModel *model = [self cellModelAtIndex:indexPath.row];
    if (!model.isNull) {
        if (model.calendarItem.isReminder) {
            EKReminder *reminder = (EKReminder *)model.calendarItem;
            reminder.completed = !reminder.completed;
            [reminder saveWithError:nil];
            CVReminderCell *cell = (CVReminderCell *)[tableView cellForRowAtIndexPath:indexPath];
            [cell.titleLabel toggleStrikeThroughForText:reminder.title completion:^{
                [self.delegate rootTableViewController:self cell:cell updatedItem:reminder];
            }];
        }
    }
}



#pragma mark - DELEGATE table view cell

- (void)calendarItemCell:(UITableViewCell *)cell tappedTime:(NSDate *)date view:(UIView *)view
{
    [self.delegate rootTableViewController:self tappedCell:cell onTime:date view:view];
}

- (void)calendarItemCell:(UITableViewCell *)cell wasTappedForItem:(EKCalendarItem *)calendarItem
{
    if (calendarItem.isReminder) {
        [self tableView:self.tableView didSelectRowAtIndexPath:[self.tableView indexPathForCell:cell]];
    }
    else {
        [self.delegate rootTableViewController:self tappedCell:cell calendarItem:calendarItem];
    }
}

- (void)calendarItemCell:(UITableViewCell *)cell wasLongPressedForItem:(EKCalendarItem *)calendarItem
{
    [self.delegate rootTableViewController:self longPressedCell:cell calendarItem:calendarItem];
}

- (void)calendarItemCell:(UITableViewCell *)cell
                 forItem:(EKCalendarItem *)calendarItem
    wasSwipedInDirection:(CVCalendarItemCellSwipedDirection)direction
{
    [self.delegate rootTableViewController:self swipedCell:cell forItem:calendarItem inDirection:direction];
}

- (void)calendarItemCell:(UITableViewCell *)cell tappedAlarmView:(UIView *)alarmView forItem:(EKCalendarItem *)calendarItem
{
    [self.delegate rootTableViewController:self tappedCell:cell alarmView:alarmView calendarItem:calendarItem];
}

- (void)calendarItemCell:(UITableViewCell *)cell tappedDeleteForItem:(EKCalendarItem *)calendarItem
{
    [self.delegate rootTableViewController:self tappedDeleteOnCell:cell calendarItem:calendarItem];
}

#pragma mark - Models

- (id)cellModelAtIndex:(NSInteger)index
{
    NSArray *models = self.cellModelArray;
    return (index >= 0 && index < (NSInteger)models.count) ? models[index] : nil;
}

- (UITableViewCell *)placeholderCellForTableView:(UITableView *)tableView
{
    static NSString *const identifier = @"CVPlaceholderCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
        cell.selectionStyle  = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor clearColor];
    }
    return cell;
}

@end

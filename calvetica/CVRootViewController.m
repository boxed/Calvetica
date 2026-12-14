//
//  CVRootViewController.m
//  calvetica
//
//  Created by Adam Kirk on 4/21/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVRootViewController.h"
#import "UIViewController+Utilities.h"
#import "CVFullDay.h"
#import "CVWeekAgenda.h"
#import "CVWeek.h"
#import "CVDetailedWeek.h"
#import "CVCompactWeek.h"
#import "CVGenericReminderViewController.h"
#import "CVManageCalendarsViewController.h"
#import "CVAllDayAlarmPickerViewController.h"
#import "CVViewOptionsPopoverViewController.h"
#import "CVSubHourPickerViewController.h"
#import "CVLandscapeWeekView.h"
#import "CVSearchViewController.h"
#import "CVInboxViewController.h"
#import "CVCalendarItemCellModel.h"
#import "CVEventStoreNotificationCenter.h"
#import "EKEvent+Store.h"
#import "CVLineButton.h"
#import "UITableView+Utilities.h"
// iPhone
#import "CVLandscapeWeekView_iPhone.h"
// iPad
#import "CVPopoverModalViewController_iPad.h"
#import "CVLandscapeWeekView_iPad.h"
#import "UILabel+Utilities.h"
#import "CVAppDelegate.h"

#define NOTCH_HEIGHT_OFFSET 55
#define WEEKDAY_LABEL_BOTTOM_MARGIN 14
// iPhones at least this wide in portrait (e.g. an unfolded foldable like the iPhone Duo)
// get a side-by-side layout: scrolling month view on the left, root table on the right
#define SPLIT_LAYOUT_MIN_WIDTH 600


typedef NS_ENUM(NSUInteger, CVRootMonthViewMoveDirection) {
    CVRootMonthViewMoveDirectionDown,
    CVRootMonthViewMoveDirectionUp
};


@interface CVRootViewController () <CVMonthTableViewControllerDelegate,
                                    CVQuickAddViewControllerDelegate,
                                    CVJumpToDateViewControllerDelegate,
                                    CVEventViewControllerDelegate,
                                    CVAlarmPickerViewControllerDelegate,
                                    CVManageCalendarsViewControllerDelegate,
                                    CVEventSnoozeViewControllerDelegate,
                                    CVViewOptionsPopoverViewControllerDelegate,
                                    CVSubHourPickerViewControllerDelegate,
                                    CVGenericReminderViewControllerDelegate,
                                    CVRootTableViewControllerDelegate,
                                    CVSearchViewControllerDelegate,
                                    CVLandscapeWeekViewDelegate>

@property (nonatomic, weak  ) IBOutlet UIControl                    *redBarPlusButton;
@property (nonatomic, strong)          CVRootTableViewController    *rootTableViewController;
@property (nonatomic, weak  ) IBOutlet CVMonthTableViewController   *monthTableViewController;
@property (nonatomic, weak  ) IBOutlet UIButton                     *openCalendarsButton;
@property (nonatomic, strong)          UIPopoverController          *nativePopoverController;
@property (nonatomic, weak  ) IBOutlet UIButton                     *showViewOptionsButton;
@property (nonatomic, assign)          CVRootTableViewMode          rootTableMode;
@property (nonatomic, weak  ) IBOutlet UITableView                  *rootTableView;
@property (nonatomic, weak  ) IBOutlet UIButton                     *monthLabelControl;
@property (nonatomic, weak  ) IBOutlet UIView                       *monthTableViewContainer;
@property (nonatomic, weak  ) IBOutlet UIView                       *redBar;
@property (nonatomic, weak  ) IBOutlet UIView                       *weekdayTitleBar;
@property (nonatomic, weak  ) IBOutlet UIView                       *bottomToolbar;
@property (nonatomic, weak  ) IBOutlet CVLineButton                 *twoBarButton;
@property (nonatomic, weak  ) IBOutlet CVLineButton                 *threeBarButton;
@property (nonatomic, weak  ) IBOutlet CVLineButton                 *fourBarButton;
@property (nonatomic, weak  ) IBOutlet CVLineButton                 *fiveBarButton;
@property (nonatomic, weak  ) IBOutlet CVLineButton                 *settingsButton;
@property (nonatomic, weak  ) IBOutlet CVLineButton                 *searchButton;

// iPhone
@property (nonatomic, assign)          CVRootMonthViewMoveDirection monthViewPushedUpDirection;

// iPad
@property (nonatomic, weak  ) IBOutlet UILabel                      *redBarMonthLabel;
@property (nonatomic, weak  ) IBOutlet UILabel                      *redBarYearLabel;
@property (nonatomic, weak  ) IBOutlet UILabel                      *grayBarWeekdayLabel;
@property (nonatomic, weak  ) IBOutlet UILabel                      *grayBarDateLabel;

// Split (wide iPhone)
@property (nonatomic, assign)          BOOL                         weekdayLabelsRepositioned;

// Week number (common to all views)
@property (nonatomic, strong)          UILabel                      *weekNumberLabel;

// Track if initial layout has been done (for iPad landscape launch fix)
@property (nonatomic, assign)          BOOL                         hasCompletedInitialLayout;

// Inbox badge
@property (nonatomic, strong)          UIView                       *inboxBadge;
@property (nonatomic, assign)          NSInteger                    pendingInboxCount;

// Permission prompt
@property (nonatomic, strong)          UIView                       *permissionPromptView;
@end


@implementation CVRootViewController

- (void)viewDidLoad
{
	[super viewDidLoad];

    [self setupNotifications];
    [self setupDefaults];
    [self setupUI];
    [self setupGestures];
    [self setUpMonthTableViewController];
    [self setupRootTableViewController];
    
    if ([CVAppDelegate hasNotch]) {
        _monthTableViewContainer.y = NOTCH_HEIGHT_OFFSET;
    }

    [self setupInboxBadge];
    [self updateInboxBadge];

    if (![EKEventStore isCalendarPermissionGranted] || ![EKEventStore isReminderPermissionGranted]) {
        [self setupPermissionPromptView];
    }
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    self.monthTableViewController.delegate  = nil;
    self.rootTableViewController.delegate   = nil;
    self.rootTableView.delegate             = nil;
    self.rootTableView.dataSource           = nil;
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [self updateSelectionSquare:NO];
    [self updateInboxBadge];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    [self layoutRedBarButtons];
    [self updateMonthShading];
    if (PAD) {
        UITableView *tableView = self.monthTableViewController.tableView;
        CGFloat oldRowHeight = tableView.rowHeight;
        CGFloat savedOffsetY = tableView.contentOffset.y;
        [self.monthTableViewController updateRowHeight];
        if (tableView.rowHeight != oldRowHeight) {
            [tableView layoutIfNeeded];
            [self reloadMonthTableView];
            CGFloat scale = (oldRowHeight > 0) ? (tableView.rowHeight / oldRowHeight) : 1.0;
            CGFloat newOffsetY = savedOffsetY * scale;
            newOffsetY = MAX(0, MIN(newOffsetY, tableView.contentSize.height - tableView.bounds.size.height));
            [tableView setContentOffset:CGPointMake(0, newOffsetY) animated:NO];
            [self updateSelectionSquare:NO];
        }
    }
    else if ([self usesSplitLayout] != (self.rootTableView.x > 0)) {
        // the view crossed the split layout width threshold (e.g. a foldable was folded/unfolded)
        [self updateLayoutAnimated:NO];
        [self updateMonthScrollEnabled];
        [self scrollMonthTableViewAnimated:NO];
        [self updateSelectionSquare:NO];
    }
}

- (void)viewSafeAreaInsetsDidChange
{
    [super viewSafeAreaInsetsDidChange];
    [self updateRootTableInsets];
    if ([CVAppDelegate hasNotch]) {
        CGFloat topHeight = [self safeAreaTopHeight];
        _monthTableViewContainer.y = topHeight;
        [self updateWeekdayTitleLabels];
        [self updateLayoutAnimated:NO];
    }
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
    [super traitCollectionDidChange:previousTraitCollection];

    if ([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previousTraitCollection]) {
        self.rootTableView.backgroundColor = calBackgroundColor();
        self.rootTableView.separatorColor = calBackgroundColor();
        [self.rootTableViewController updateAppearanceForTraitChange];
        [self.rootTableView reloadData];
        self.weekNumberLabel.textColor = calTextColor();
        self.weekNumberLabel.backgroundColor = calBackgroundColor();
    }
}

- (void)viewDidAppearAfterLoad:(BOOL)animated
{
    [super viewDidAppearAfterLoad:animated];
    
    self.selectedDate = self.todaysDate;
    [self refreshUIAnimated:NO];
    [self updateInboxBadge];

    if (![EKEventStore isCalendarPermissionGranted] || ![EKEventStore isReminderPermissionGranted]) {
        [self requestCalendarAccessWithCompletion:^(BOOL eventGranted) {
            [EKEventStore setPermissionGranted:eventGranted];
            [self rebuildPermissionPromptIfNeeded];
        }];
    }

    [self updateLayoutAnimated:NO];
}

#pragma mark (rotation)

- (UIInterfaceOrientationMask)supportedInterfaceOrientations
{
    if (PAD) {
        return UIInterfaceOrientationMaskAll;
    }
    else {
        return UIInterfaceOrientationMaskPortrait;
    }
}

// iPad
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator
{
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    if (PAD) {
        self.monthTableViewController.selectedDayView.hidden = YES;
        for (CVPopoverModalViewController_iPad *controller in self.popoverModalViewControllers) {
            controller.view.hidden = YES;
        }
    }
    
    // Capture scroll position relative to visible area before transition
    UITableView *tableView = self.monthTableViewController.tableView;
    CGFloat savedContentOffsetY = tableView.contentOffset.y;
    CGFloat savedRowHeight = tableView.rowHeight;

    [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
        self.monthTableViewController.selectedDayView.hidden = NO;

        [self updateWeekdayTitleLabels];
        [self updateLayoutAnimated:NO];
        [self reloadMonthTableView];

        // Restore scroll position proportionally based on row height change
        UITableView *tv = self.monthTableViewController.tableView;
        CGFloat newRowHeight = tv.rowHeight;
        CGFloat scale = (savedRowHeight > 0) ? (newRowHeight / savedRowHeight) : 1.0;
        CGFloat newOffsetY = savedContentOffsetY * scale;
        newOffsetY = MAX(0, MIN(newOffsetY, tv.contentSize.height - tv.bounds.size.height));
        [tv setContentOffset:CGPointMake(0, newOffsetY) animated:NO];

        [self updateSelectionSquare:NO];
        
        if (PAD) {
            for (CVPopoverModalViewController_iPad *popoverController in self.popoverModalViewControllers) {
                popoverController.view.hidden = NO;
                [popoverController layout];
            }
        }
    }];
}


#pragma mark (appearance)

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}




#pragma mark - Actions

- (void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender
{
    if ([segue.identifier isEqualToString:@"CVMonthTableViewController"]) {
        self.monthTableViewController = segue.destinationViewController;
    }
    else if ([segue.identifier isEqualToString:@"WeekViewSegue"]) {
        if (PAD) {
            CVLandscapeWeekView_iPad *landscapeWeekView = [segue destinationViewController];
            landscapeWeekView.delegate                  = self;
            landscapeWeekView.startDate                 = [NSDate date];
        }
        else {
            CVLandscapeWeekView_iPhone *landscapeWeekView = [segue destinationViewController];
            landscapeWeekView.delegate                    = self;
            landscapeWeekView.startDate                   = [NSDate date];
            // Must be full screen: a sheet presentation gets rounded corners and, more
            // importantly, doesn't get to pick the interface orientation, so the week view
            // would stay in portrait while the device is held in landscape.
            landscapeWeekView.modalPresentationStyle      = UIModalPresentationFullScreen;
        }
    }
    else if ([segue.identifier isEqualToString:@"SearchSegue"]) {
        CVSearchViewController *searchViewController = [segue destinationViewController];
        searchViewController.delegate = self;
    }
}

- (IBAction)closeSettings:(UIStoryboardSegue *)segue
{
    [self refreshUIBasedOnChangedSettings];
	if (PAD) {
		if (self.nativePopoverController) {
			[self.nativePopoverController dismissPopoverAnimated:YES];
			self.nativePopoverController = nil;
		}
	}
	else {
		[self dismissViewControllerAnimated:YES completion:nil];
	}
}

- (IBAction)handleSwipeOnTableView:(UISwipeGestureRecognizer *)gesture
{
    if (self.rootTableMode == CVRootTableViewModeWeek) {
        NSDate *newSelectedDate = nil;

        if (gesture.direction == UISwipeGestureRecognizerDirectionLeft) {
            newSelectedDate = [self.selectedDate mt_oneWeekNext];
        }
        else if (gesture.direction == UISwipeGestureRecognizerDirectionRight) {
            newSelectedDate = [self.selectedDate mt_oneWeekPrevious];
        }

        if (newSelectedDate) {
            self.selectedDate = newSelectedDate;
            [self reloadMonthTableView];
            [self scrollMonthTableViewAnimated:YES];
            [self reloadRootTableViewWithCompletion:^{
                [self scrollRootTableViewAnimated:YES];
            }];
        }
    }
}

- (IBAction)handleLongPressOnPlusButtonGesture:(UILongPressGestureRecognizer *)gesture
{
	if (gesture.state != UIGestureRecognizerStateBegan) return;

    CVGenericReminderViewController *genericReminderViewController = [CVGenericReminderViewController new];
    genericReminderViewController.delegate = self;

    if (PAD) {
        // resize view so that it doesn't have the black space at the bottom
        CGRect f = genericReminderViewController.view.frame;
        f.size.height -= IPHONE_KEYBOARD_PORTRAIT_HEIGHT;
        [genericReminderViewController.view setFrame:f];
        [self presentPopoverModalViewController:genericReminderViewController
                                        forView:self.redBarPlusButton
                                       animated:YES];
    }
    else {
        [self presentFullScreenModalViewController:genericReminderViewController animated:YES];
    }
}

- (IBAction)handleLongPressOnMonthTitleGesture:(UILongPressGestureRecognizer *)gesture
{
	if (gesture.state != UIGestureRecognizerStateBegan) return;

    NSDate *chosenDate                      = [[NSDate date] mt_startOfCurrentDay];
    self.monthTableViewController.startDate = [[chosenDate mt_dateWeeksBefore:100] mt_startOfCurrentWeek];
    self.selectedDate                       = chosenDate;
    [self reloadMonthTableView];
    [self scrollMonthTableViewAnimated:YES];
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:YES];
    }];
    [self updateSelectionSquare:YES];
    [self updateMonthAndDayLabels];
}

- (IBAction)showCalendarsButtonWasTapped:(id)sender
{
    CVManageCalendarsViewController *manageCalendarsController = [CVManageCalendarsViewController new];
    manageCalendarsController.delegate = self;

    if (PAD) {
        [self presentPopoverModalViewController:manageCalendarsController forView:self.openCalendarsButton animated:YES];
    }
    else {
        [self presentPageModalViewController:manageCalendarsController animated:YES completion:nil];
    }
}

- (IBAction)showViewOptionsButtonWasTapped:(id)sender
{
    CVViewOptionsPopoverViewController *viewOptionsPopover = [[CVViewOptionsPopoverViewController alloc] init];
    viewOptionsPopover.delegate = self;
    viewOptionsPopover.currentViewMode = (CVViewOptionsPopoverOption)self.rootTableMode;
    viewOptionsPopover.pendingInboxCount = self.pendingInboxCount;
    viewOptionsPopover.popoverBackdropColor = calTertiaryText();
    if (PAD) {
        viewOptionsPopover.attachPopoverArrowToSide = CVPopoverModalAttachToSideBottom;
    }
    else {
        viewOptionsPopover.attachPopoverArrowToSide = CVPopoverModalAttachToSideRight;
    }
    [self presentPopoverModalViewController:viewOptionsPopover forView:sender animated:YES];
}

- (IBAction)redBarPlusButtonWasTapped:(UITapGestureRecognizer *)gesture
{
    if (PAD) {
        [self showQuickAddWithDefault:NO
                         durationMode:NO
                                 date:self.selectedDate
                                title:nil
                                 view:gesture.view];
    }
    else {
       	[self showQuickAddWithDefault:NO
                         durationMode:NO
                                 date:self.selectedDate
                                title:nil
                                 view:nil];
    }
}

- (IBAction)monthLabelWasTapped:(UITapGestureRecognizer *)gesture
{
    CVEventDayViewController *eventDayViewController = [[CVEventDayViewController alloc] init];
    eventDayViewController.initialDate = self.selectedDate;

    CVJumpToDateViewController *jumpToDateController = [[CVJumpToDateViewController alloc]
                                                               initWithContentViewController:eventDayViewController];
    jumpToDateController.delegate = self;

    if (PAD) {
        jumpToDateController.popoverArrowDirection = CVPopoverArrowDirectionTopLeft;
        jumpToDateController.attachPopoverArrowToSide = CVPopoverModalAttachToSideBottom;
        [self presentPopoverModalViewController:jumpToDateController forView:gesture.view animated:YES];
    }
    else {
        [self presentPageModalViewController:jumpToDateController animated:YES completion:nil];
    }
}

- (IBAction)twoBarButtonWasTapped:(id)sender
{
    self.rootTableMode = CVRootTableViewModeFull;
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:NO];
    }];
}

- (IBAction)threeBarButtonWasTapped:(id)sender
{
    self.rootTableMode = CVRootTableViewModeAgenda;
    [self reloadRootTableViewWithCompletion:nil];
}

- (IBAction)fourBarButtonTapped:(id)sender
{
    self.rootTableMode = CVRootTableViewModeWeek;
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:NO];
    }];
}

- (IBAction)fiveBarButtonWasTapped:(id)sender
{
    self.rootTableMode = CVRootTableViewModeDetailedWeek;
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:NO];
    }];
}

- (IBAction)handleEventTableViewPinchGesture:(UIPinchGestureRecognizer *)sender
{
	if (sender.state != UIGestureRecognizerStateEnded) return;

    if (sender.scale < 1) {
        if (self.rootTableMode < CVRootTableViewModeCompactWeek) {
            self.rootTableMode += 1;
        }
    }
    else {
        if (self.rootTableMode > CVRootTableViewModeFull) {
            self.rootTableMode -= 1;
        }
    }

    if (self.rootTableMode == CVRootTableViewModeFull) {
        [UIApplication showBezelWithTitle:@"Full Day"];
    }
    else if (self.rootTableMode == CVRootTableViewModeAgenda) {
        [UIApplication showBezelWithTitle:@"Agenda"];
    }
    else if (self.rootTableMode == CVRootTableViewModeWeek) {
        [UIApplication showBezelWithTitle:@"Week"];
    }
    else if (self.rootTableMode == CVRootTableViewModeDetailedWeek) {
        [UIApplication showBezelWithTitle:@"Detail Week"];
    }
    else if (self.rootTableMode == CVRootTableViewModeCompactWeek) {
        [UIApplication showBezelWithTitle:@"Compact Week"];
    }

    [self reloadRootTableViewWithCompletion:nil];
}

- (IBAction)settingsButtonWasTapped:(id)sender
{
    [self openSettingsWithCompletionHandler:nil];
}

- (IBAction)searchButtonWasTapped:(id)sender
{
    [self openSearch];
}



#pragma mark (iphone)

- (IBAction)monthTableViewWasSwiped:(UISwipeGestureRecognizer *)gesture
{
    if (gesture.state != UIGestureRecognizerStateEnded) return;

    if (gesture.direction == UISwipeGestureRecognizerDirectionLeft) {
        if (self.monthViewPushedUpDirection == CVRootMonthViewMoveDirectionDown) {
            self.selectedDate = [self.selectedDate mt_oneMonthNext];
            [self updateLayoutAnimated:YES];
        }
        else {
            self.selectedDate = [self.selectedDate mt_dateWeeksAfter:2];
            [self updateLayoutAnimated:NO];
        }
        [self updateSelectionSquare:YES];
        [self updateMonthAndDayLabels];
        [self scrollMonthTableViewAnimated:YES];
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:YES];
        }];
    }
    else if (gesture.direction == UISwipeGestureRecognizerDirectionRight) {
        if (self.monthViewPushedUpDirection == CVRootMonthViewMoveDirectionDown) {
            self.selectedDate = [self.selectedDate mt_oneMonthPrevious];
            [self updateLayoutAnimated:YES];
        }
        else {
            self.selectedDate = [self.selectedDate mt_dateWeeksBefore:2];
            [self updateLayoutAnimated:NO];
        }
        [self updateSelectionSquare:YES];
        [self updateMonthAndDayLabels];
        [self scrollMonthTableViewAnimated:YES];
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:YES];
        }];
    }
	else if (gesture.direction == UISwipeGestureRecognizerDirectionUp) {
		[self moveMonthView:CVRootMonthViewMoveDirectionUp animated:YES];
	}
	else if (gesture.direction == UISwipeGestureRecognizerDirectionDown) {
		[self moveMonthView:CVRootMonthViewMoveDirectionDown animated:YES];
	}
}

#pragma mark (iPad)

- (IBAction)handleThreeFingerSwipeOnMonthView:(UISwipeGestureRecognizer *)gesture
{
    [self showWeekView];
}

- (IBAction)dayViewHeaderTapped:(id)sender
{
	[self scrollMonthTableViewAnimated:YES];
    [self updateSelectionSquare:YES];
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:YES];
    }];
}

- (IBAction)showWeekViewButtonWasTapped:(id)sender
{
    [self showWeekView];
}




#pragma mark - Public

- (void)setSelectedDate:(NSDate *)selectedDate
{
    _selectedDate = selectedDate;
    self.monthTableViewController.selectedDate = selectedDate;
    self.rootTableViewController.selectedDate = selectedDate;
    [self updateWeekNumberLabel];
}

- (void)showQuickAddWithTitle:(NSString *)title date:(NSDate *)date
{
    [self showQuickAddWithDefault:YES
                     durationMode:NO
                             date:date
                            title:title
                             view:self.redBarPlusButton];
}

- (void)showSnoozeDialogForEvent:(EKEvent *)snoozeEvent
{
	CVEventSnoozeViewController *eventSnoozeController = [[CVEventSnoozeViewController alloc] init];
	eventSnoozeController.event = snoozeEvent;
	eventSnoozeController.delegate = self;

	// hide the keyboard if its up
	[self.view endEditing:YES];

	[self presentFullScreenModalViewController:eventSnoozeController animated:YES];
}

- (void)refreshUIAnimated:(BOOL)animated
{
    [self redrawMonthTableView];
    [self scrollMonthTableViewAnimated:animated];
    [self updateSelectionSquare:animated];
    [self updateLayoutAnimated:animated];
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:animated];
    }];
    [self updateWeekdayTitleLabels];
    [self updateMonthAndDayLabels];
    [self updateWeekNumberLabel];
}





#pragma mark - DELEGATE root table view

- (void)rootTableViewController:(CVRootTableViewController *)controller didScrollToDay:(NSDate *)date
{
    self.selectedDate = date;
    [self updateSelectionSquare:YES];
    [self scrollMonthTableViewAnimated:YES];
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
                           cell:(UITableViewCell *)cell
                    updatedItem:(EKCalendarItem *)item
{
    NSDate *date = item.mys_date ?: [NSDate date];
    [self.monthTableViewController reloadRowForDate:date];
    [self reloadRootTableViewWithCompletion:nil];
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
                     tappedCell:(UITableViewCell *)cell
                   calendarItem:(EKCalendarItem *)calendarItem
{
    if (calendarItem && calendarItem.isEvent) {
        CVEventViewController *eventViewController = [[CVEventViewController alloc] initWithEvent:(EKEvent *)calendarItem
                                                                                          andMode:CVEventModeDetails];
        eventViewController.delegate = self;
        if (PAD) {
            eventViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideLeft;
            eventViewController.popoverArrowDirection = (CVPopoverArrowDirectionRightTop |
                                                         CVPopoverArrowDirectionRightMiddle |
                                                         CVPopoverArrowDirectionRightBottom);
            [self presentPopoverModalViewController:eventViewController
                                            forView:cell
                                           animated:YES];
        }
        else {
            [self presentPageModalViewController:eventViewController animated:YES completion:nil];
        }
    }
    
    else if (calendarItem && calendarItem.isReminder) {
        if (calendarItem.isReminder) {
            NSIndexPath *ip         = [self.rootTableView indexPathForCell:cell];
            EKReminder *reminder    = (EKReminder *)calendarItem;
            reminder.completed      = !reminder.completed;
            [reminder saveWithError:nil];
            // nil when the cell is no longer in the table
            if (ip) {
                [self.rootTableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
            }
            else {
                [self.rootTableView reloadData];
            }
        }
    }

    else if ([cell isKindOfClass:[CVEventCell class]]) {
        [self showQuickAddWithDefault:YES
                         durationMode:YES
                                 date:[(CVEventCell *)cell date]
                                title:nil
                                 view:cell];
    }
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
                     tappedCell:(UITableViewCell *)cell
                         onTime:(NSDate *)time
                           view:(UIView *)view
{
    CVSubHourPickerViewController *subHourPickerViewController = [[CVSubHourPickerViewController alloc]
                                                                  initWithDate:time];
    subHourPickerViewController.delegate = self;
    subHourPickerViewController.popoverBackdropColor = patentedRed;
    subHourPickerViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideRight;
    subHourPickerViewController.popoverArrowDirection = (CVPopoverArrowDirectionLeftTop |
                                                         CVPopoverArrowDirectionLeftMiddle |
                                                         CVPopoverArrowDirectionLeftBottom);
    [self presentPopoverModalViewController:subHourPickerViewController
                                    forView:view
                                   animated:YES];
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
                longPressedCell:(UITableViewCell *)cell
                   calendarItem:(EKCalendarItem *)calendarItem
{
    if ([cell isKindOfClass:[CVEventCell class]]) {
        [self showQuickAddWithDefault:YES
                         durationMode:YES
                                 date:[(CVEventCell *)cell date]
                                title:nil
                                 view:cell];
    }
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
                     swipedCell:(UITableViewCell *)cell
                        forItem:(EKCalendarItem *)calendarItem
                    inDirection:(CVCalendarItemCellSwipedDirection)direction
{
	if (direction == CVCalendarItemCellSwipedDirectionLeft) {
		self.selectedDate = [self.selectedDate mt_oneDayNext];
	}
	else {
        self.selectedDate = [self.selectedDate mt_oneDayPrevious];
	}
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:YES];
    }];
    [self updateSelectionSquare:YES];
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
                     tappedCell:(UITableViewCell *)cell
                      alarmView:(UIView *)alarmView
                   calendarItem:(EKCalendarItem *)calendarItem
{
    if (calendarItem.mys_isAllDay) {
        CVAllDayAlarmPickerViewController *alarmPickerViewController = [[CVAllDayAlarmPickerViewController alloc] init];
        alarmPickerViewController.delegate                  = self;
        alarmPickerViewController.calendarItem              = calendarItem;
        alarmPickerViewController.popoverBackdropColor      = patentedRed;
        alarmPickerViewController.attachPopoverArrowToSide  = CVPopoverModalAttachToSideLeft;
        alarmPickerViewController.popoverArrowDirection     = (CVPopoverArrowDirectionRightTop |
                                                               CVPopoverArrowDirectionRightMiddle |
                                                               CVPopoverArrowDirectionRightBottom);
        [self presentPopoverModalViewController:alarmPickerViewController
                                        forView:alarmView
                                       animated:YES];
    } else {
        CVAlarmPickerViewController *alarmPickerViewController = [[CVAlarmPickerViewController alloc] init];
        alarmPickerViewController.delegate = self;
        alarmPickerViewController.calendarItem = calendarItem;
        alarmPickerViewController.popoverBackdropColor = patentedRed;
        alarmPickerViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideLeft;
        alarmPickerViewController.popoverArrowDirection = (CVPopoverArrowDirectionRightTop |
                                                           CVPopoverArrowDirectionRightMiddle |
                                                           CVPopoverArrowDirectionRightBottom);
        [self presentPopoverModalViewController:alarmPickerViewController
                                        forView:alarmView animated:YES];
    }
}

- (void)rootTableViewController:(CVRootTableViewController *)controller
             tappedDeleteOnCell:(CVEventCell *)cell
                   calendarItem:(EKCalendarItem *)calendarItem
{
	// find the cell of the event that was deleted. If it was not on an even hour its agenda mode, delete the cell.
    NSIndexPath *indexPath = [self.rootTableView indexPathForRowContainingView:cell];

	if (calendarItem.isEvent) {
        EKEvent *eventToDelete = (EKEvent *)calendarItem;

        // Only once the delete is confirmed: a repeating event asks first, and a
        // cancelled delete would leave the list one model short of the table.
        [eventToDelete removeThenDoActionBlock:^(void) {
            [self.rootTableViewController removeCalendarItem:calendarItem];
            // the cell may have scrolled off, or the table reloaded, by now
            if (!indexPath) {
                [self.rootTableView reloadData];
                return;
            }
            // Follow what the list actually did: it drops the row, or (full day, an
            // event on the hour) keeps it as an empty slot. Guessing from the event
            // gets continued events wrong, and UIKit throws on a row count mismatch.
            UITableView *tableView  = self.rootTableView;
            NSInteger section       = indexPath.section;
            // the confirm alert can stay up while the table reloads underneath it
            if (section >= tableView.numberOfSections ||
                indexPath.row >= [tableView numberOfRowsInSection:section]) {
                [tableView reloadData];
                return;
            }
            NSInteger shownRows     = [tableView numberOfRowsInSection:section];
            NSInteger modelRows     = [tableView.dataSource tableView:tableView numberOfRowsInSection:section];
            if (modelRows == shownRows - 1) {
                [tableView beginUpdates];
				[tableView deleteRowsAtIndexPaths:@[indexPath]
                                 withRowAnimation:UITableViewRowAnimationFade];
                [tableView endUpdates];
            }
            else if (modelRows == shownRows) {
                [tableView reloadRowsAtIndexPaths:@[indexPath]
                                 withRowAnimation:UITableViewRowAnimationFade];
            }
            else {
                [tableView reloadData];
            }
        } cancelBlock:^(void) {}];

        // if it repeats we need to reload all the rows in ase dots for this week appear on other weeks
        if (eventToDelete.hasRecurrenceRules || ![eventToDelete fitsWithinWeekOfDate:self.selectedDate]) {
            [self.monthTableViewController reloadTableView];
        } else {
            [self.monthTableViewController reloadRowForDate:self.selectedDate];
        }
    }
}





#pragma mark - DELEGATE month table view

- (void)monthTableViewController:(CVMonthTableViewController *)controller
                      tappedCell:(CVWeekTableViewCell *)cell
                          onDate:(NSDate *)date
{
    BOOL monthChanged = ![date mt_isWithinSameMonth:self.selectedDate];
    self.selectedDate = date;
    [self updateSelectionSquare:YES];
    [self updateMonthAndDayLabels];
    [self reloadRootTableViewWithCompletion:^{
        [self scrollRootTableViewAnimated:YES];
    }];
    if (!PAD && ![self usesSplitLayout]) {
        if (monthChanged) {
            [self updateLayoutAnimated:YES];
        }
        [self scrollMonthTableViewAnimated:YES];
    }
}

- (void)monthTableViewController:(CVMonthTableViewController *)controller
               longPressedOnCell:(CVWeekTableViewCell *)cell
                          onDate:(NSDate *)date
                 placeholderView:(UIView *)placeholder
{
    self.selectedDate = date;

    [self showQuickAddWithDefault:NO
                     durationMode:NO
                             date:date
                            title:nil
                             view:placeholder];

    [placeholder removeFromSuperview];
}




#pragma mark - DELEATE manage calendars

- (void)manageCalendarsViewController:(CVManageCalendarsViewController *)controller
                  didFinishWithResult:(CVManageCalendarsResult)result
{
    if (result == CVManageCalendarsResultModified) {
        [self refreshUIAnimated:YES];
    }

    if (PAD) {
        [self dismissPopoverModalViewControllerAnimated:YES];
    }
    else {
        [self dismissPageModalViewControllerAnimated:YES completion:nil];
    }
}




#pragma mark - DELEGATE quick add

- (void)quickAddViewController:(CVQuickAddViewController *)controller
         didCompleteWithAction:(CVQuickAddResult)result
{
    if (result == CVQuickAddResultSaved) {
        [UIApplication showBezelWithTitle:@"Event Added"];
        [self refreshUIAnimated:YES];
    }

    if (PAD) {
        [self dismissPopoverModalViewControllerAnimated:YES];
    }
    else {
        [self dismissFullScreenModalViewControllerAnimated:YES];
    }

    if (result == CVQuickAddResultSaved) {
        [self reloadMonthTableViewRowsForEvent:(EKEvent *)controller.calendarItem];
    }
    else if (result == CVQuickAddResultMore) {
        CVEventViewController *eventViewController = [[CVEventViewController alloc]
                                                      initWithEvent:(EKEvent *)controller.calendarItem
                                                      andMode:CVEventModeDetails];
        eventViewController.delegate = self;
        if (PAD) {
            [self presentPopoverModalViewController:eventViewController
                                            forView:controller.popoverTargetView
                                           animated:YES];
        }
        else {
            [self presentPageModalViewController:eventViewController
                                        animated:YES
                                      completion:nil];
        }
    }
}




#pragma mark - DELEGATE jump to date

- (void)jumpToDateViewController:(CVJumpToDateViewController *)controller
             didFinishWithResult:(CVJumpToDateResult)result
{
	if (result == CVJumpToDateResultDateChosen) {
        NSDate *chosenDate = controller.chosenDate;
        self.monthTableViewController.startDate = [[chosenDate mt_dateWeeksBefore:100] mt_startOfCurrentWeek];
        self.selectedDate = chosenDate;
        [self refreshUIAnimated:YES];
    }

    if (PAD) {
        [self dismissPopoverModalViewControllerAnimated:YES];
    }
    else {
        [self dismissPageModalViewControllerAnimated:YES completion:nil];
    }
}




#pragma mark - DELEGATE event view controller

- (void)eventViewController:(CVEventViewController *)controller didFinishWithResult:(CVEventResult)result
{
    if (result == CVEventResultSaved) {
        [self reloadRootTableViewWithCompletion:nil];
        [self reloadMonthTableView];
    }
    else if (result == CVEventResultDeleted) {       
        [self reloadRootTableViewWithCompletion:nil];
        [self reloadMonthTableView];
    }

    if (result == CVEventResultSaved || result == CVEventResultDeleted) {
        // if they moved it to a different day, that could be any day.
        [self.monthTableViewController reloadTableView];
    }

    if (PAD) {
        [self dismissPopoverModalViewControllerAnimated:YES];
    }
    else {
        [self dismissPageModalViewControllerAnimated:YES completion:nil];
    }
}




#pragma mark - DELEGATE alarm picker

- (void)alarmPicker:(CVAlarmPickerViewController *)picker didFinishWithResult:(CVAlarmPickerResult)result
{
    [self dismissPopoverModalViewControllerAnimated:YES];
    [self.rootTableView reloadData];
}




#pragma mark - DELEGATE snooze view controller

- (void)eventSnoozeViewController:(CVEventSnoozeViewController *)controller
              didFinishWithResult:(CVEventSnoozeResult)result
{
    self.selectedDate = [controller.event.startingDate mt_startOfCurrentDay];
    [self refreshUIAnimated:NO];

    [self dismissFullScreenModalViewControllerAnimated:YES];

	if (result == CVEventSnoozeResultShowDetails) {
        CVEventViewController *eventViewController = [[CVEventViewController alloc] initWithEvent:controller.event
                                                                                          andMode:CVEventModeDetails];
        eventViewController.delegate = self;
        if (PAD) {
            [self presentPopoverModalViewController:eventViewController
                                            forView:self.redBarPlusButton animated:YES];
            [self.monthTableViewController scrollToRowForDate:controller.event.startingDate
                                                     animated:YES
                                               scrollPosition:UITableViewScrollPositionTop];
        }
        else {
            [self presentPageModalViewController:eventViewController animated:YES completion:nil];
        }
    }
}




#pragma mark - DELEGATE view options popover

- (void)viewOptionsViewController:(CVViewOptionsPopoverViewController *)viewOptionsViewController
                  didSelectOption:(CVViewOptionsPopoverOption)option
                 byPressingButton:(CVRoundedToggleButton *)button
{

	[self dismissPopoverModalViewControllerAnimated:YES];
	
    if (option == CVViewOptionsPopoverOptionFullDayView) {
        self.rootTableMode = CVRootTableViewModeFull;
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:NO];
        }];
    }

    else if (option == CVViewOptionsPopoverOptionAgendaView) {
        self.rootTableMode = CVRootTableViewModeAgenda;
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:NO];
        }];
    }

    else if (option == CVViewOptionsPopoverOptionWeekView) {
        self.rootTableMode = CVRootTableViewModeWeek;
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:NO];
        }];
    }

    else if (option == CVViewOptionsPopoverOptionDetailedWeekView) {
        self.rootTableMode = CVRootTableViewModeDetailedWeek;
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:NO];
        }];
    }

    else if (option == CVViewOptionsPopoverOptionCompactWeekView) {
        self.rootTableMode = CVRootTableViewModeCompactWeek;
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:NO];
        }];
    }

    else if (option == CVViewOptionsPopoverOptionSearch) {
        [self openSearch];
    }

    else if (option == CVViewOptionsPopoverOptionInbox) {
        [self openInbox];
    }

	else if (option == CVViewOptionsPopoverOptionSettings) {
		[self openSettingsWithCompletionHandler:nil];
	}
}

- (void)viewOptionsViewControllerDidRequestToClose:(CVViewOptionsPopoverViewController *)viewOptionsViewController 
{
	[self dismissPopoverModalViewControllerAnimated:YES];
}




#pragma mark - DELEGATE sub hour picker

- (void)subHourPicker:(CVSubHourPickerViewController *)subHourPicker
          didPickDate:(NSDate *)date
{
    [self dismissPopoverModalViewControllerAnimated:YES];
    [self showQuickAddWithDefault:YES
					 durationMode:YES
							 date:date
                            title:nil
							 view:self.redBarPlusButton];
}

- (void)subHourPicker:(CVSubHourPickerViewController *)subHourPicker
  didFinishWithResult:(CVSubHourPickerViewControllerResult)result
{
    [self dismissPopoverModalViewControllerAnimated:YES];
}




#pragma mark - DELEGATE search view controller

- (void)searchViewController:(CVSearchViewController *)searchViewController
         didFinishWithResult:(CVSearchViewControllerResult)result
{
    if (!PAD) {
        [self dismissViewControllerAnimated:YES completion:NULL];
    }
    else {
        [self dismissPopoverModalViewControllerAnimated:YES];
    }
}

- (void)searchViewController:(CVSearchViewController *)controller tappedCell:(CVSearchEventCell *)cell
{
    if (PAD) {
        CVEventViewController *eventViewController = [[CVEventViewController alloc] initWithEvent:cell.event
                                                                                          andMode:CVEventModeDetails];
        eventViewController.delegate = self;
        eventViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideLeft;
        eventViewController.popoverArrowDirection = (CVPopoverArrowDirectionRightTop |
                                                     CVPopoverArrowDirectionRightMiddle |
                                                     CVPopoverArrowDirectionRightBottom);
        [self presentPopoverModalViewController:eventViewController
                                        forView:cell
                                       animated:YES];
    }
    else {
        [self dismissViewControllerAnimated:YES completion:^{
            CVEventViewController *eventViewController = [[CVEventViewController alloc] initWithEvent:cell.event
                                                                                              andMode:CVEventModeDetails];
            eventViewController.delegate = self;
            [self presentPageModalViewController:eventViewController animated:YES completion:nil];
        }];
    }
}






#pragma mark - DELEGATE generic reminder

- (void)genericReminderViewController:(CVGenericReminderViewController *)controller
                  didFinishWithResult:(CVGenericReminderViewControllerResult)result
{
    if (result == CVGenericReminderViewControllerResultAdded) {
        self.selectedDate = [NSDate date];
        [self reloadMonthTableView];
        [self scrollMonthTableViewAnimated:YES];
        [self reloadRootTableViewWithCompletion:^{
            [self scrollRootTableViewAnimated:YES];
        }];
    }

    if (PAD) {
        [self dismissPopoverModalViewControllerAnimated:YES];
    }
    else {
        [self dismissFullScreenModalViewControllerAnimated:YES];
    }
}









#pragma mark - DELEGATE landscape week view

- (void)landscapeWeekViewController:(CVLandscapeWeekView *)controller
                didFinishWithResult:(CVLandscapeWeekViewResult)result
{
	[self.monthTableViewController reloadTableView];
    if (result != CVLandscapeWeekViewResultModified) {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}




#pragma mark - DELEGATE gesture recognizer

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer
{
    // We allow taps and long presses to occur at the same time. This lets us select a day when
    // the user is long pressing on a day.
    if ([gestureRecognizer isKindOfClass:[CVTapGestureRecognizer class]] &&
        [otherGestureRecognizer isKindOfClass:[UILongPressGestureRecognizer class]])
    {
        return YES;
    }
    return NO;
}






#pragma mark - Notifications

- (void)orientationDidChange:(NSNotification *)notification
{
    if (PAD) {
        if (self.view.window) return;
        [self updateLayoutAnimated:YES];
    }
    else {
        UIDeviceOrientation deviceOrientation = [UIDevice currentDevice].orientation;

        if (deviceOrientation == UIInterfaceOrientationPortrait || deviceOrientation == UIInterfaceOrientationPortraitUpsideDown) {

            // if the landscape week view isn't even up, don't dismiss it, just return
            if (![self.presentedViewController isKindOfClass:[CVLandscapeWeekView_iPhone class]]) {
                return;
            }

            [self dismissViewControllerAnimated:YES completion:nil];
        }
        else if (deviceOrientation == UIInterfaceOrientationLandscapeLeft || deviceOrientation == UIInterfaceOrientationLandscapeRight) {

            // if a modal view controller is already being displayed, return
            if (self.presentedViewController) return;

            if ([CVAppDelegate hasNotch]) {
                [self performSegueWithIdentifier:@"WeekViewSegue" sender:self];
            }
            
        }
    }
}

- (void)eventStoreChanged:(NSNotification *)notif
{
    [self updateInboxBadge];

    CVEventStoreNotification *notification = [notif object];

    if (notification.source == CVNotificationSourceExternal) {
        [[EKEventStore sharedStore] clearRemindersCacheAndReloadWithCompletion:^{
            [MTq main:^{
                [self redrawMonthTableView];
                [self reloadRootTableViewWithCompletion:nil];
            }];
        }];
        return;
    }

    EKCalendarItem *calendarItem = notification.calendarObject;

    if (calendarItem) {
        if (calendarItem.isEvent) {
            EKEvent *event = (EKEvent *)calendarItem;
            [self reloadMonthTableViewRowsForEvent:event];
        }
        else if (notification.changeType != CVNotificationChangeTypeUpdate) {
            [[EKEventStore sharedStore] clearRemindersCacheAndReloadWithCompletion:^{
                [MTq main:^{
                    [self redrawMonthTableView];
                    [self reloadRootTableViewWithCompletion:nil];
                }];
            }];
        }
    }
}

- (void)sharedSettingsChanged
{
    [self refreshUIBasedOnChangedSettings];
}




#pragma mark - Private

- (CGFloat)safeAreaTopHeight
{
    CGFloat safeAreaTop = self.view.window.safeAreaInsets.top;
    if (safeAreaTop > 20) {
        // Device has notch or Dynamic Island - use safe area plus margin for weekday labels
        return safeAreaTop + WEEKDAY_LABEL_BOTTOM_MARGIN;
    }
    return 0;
}

#pragma mark (setup)

- (void)setupGestures
{
    UIPinchGestureRecognizer *pinchOnRootTableViewToToggleMode  = [[UIPinchGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(handleEventTableViewPinchGesture:)];
    [self.rootTableView addGestureRecognizer:pinchOnRootTableViewToToggleMode];

    UISwipeGestureRecognizer *swipeLeftOnRootTableView          = [[UISwipeGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(handleSwipeOnTableView:)];
    swipeLeftOnRootTableView.direction                          = UISwipeGestureRecognizerDirectionLeft;
    [self.rootTableView addGestureRecognizer:swipeLeftOnRootTableView];

    UISwipeGestureRecognizer *swipeRightOnRootTableView         = [[UISwipeGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(handleSwipeOnTableView:)];
    [self.rootTableView addGestureRecognizer:swipeRightOnRootTableView];

    UITapGestureRecognizer *tapOnRedBarPlusButton               = [[UITapGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(redBarPlusButtonWasTapped:)];
    [self.redBarPlusButton addGestureRecognizer:tapOnRedBarPlusButton];

    UILongPressGestureRecognizer *longPressOnRedBarPlusButton   = [[UILongPressGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(handleLongPressOnPlusButtonGesture:)];
    [self.redBarPlusButton addGestureRecognizer:longPressOnRedBarPlusButton];

    UITapGestureRecognizer *tapOnRedBarMonthLabel               = [[UITapGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(monthLabelWasTapped:)];
    [self.monthLabelControl addGestureRecognizer:tapOnRedBarMonthLabel];

    UILongPressGestureRecognizer *longPressOnRedBarMonthLabel   = [[UILongPressGestureRecognizer alloc]
                                                                   initWithTarget:self
                                                                   action:@selector(handleLongPressOnMonthTitleGesture:)];
    [self.monthLabelControl addGestureRecognizer:longPressOnRedBarMonthLabel];

    if (PAD) {
        UISwipeGestureRecognizer *swipeRightOnMonthViewWithThreeFingers = [[UISwipeGestureRecognizer alloc]
                                                                           initWithTarget:self
                                                                           action:@selector(handleThreeFingerSwipeOnMonthView:)];
        swipeRightOnMonthViewWithThreeFingers.numberOfTouchesRequired   = 3;
        swipeRightOnMonthViewWithThreeFingers.direction                 = (UISwipeGestureRecognizerDirectionLeft |
                                                                           UISwipeGestureRecognizerDirectionRight);
        [self.monthTableViewController.tableView addGestureRecognizer:swipeRightOnMonthViewWithThreeFingers];
    }
    else {
        UISwipeGestureRecognizer *swipeRightOnMonthTableView            = [[UISwipeGestureRecognizer alloc]
                                                                           initWithTarget:self
                                                                           action:@selector(monthTableViewWasSwiped:)];
        swipeRightOnMonthTableView.direction                            = UISwipeGestureRecognizerDirectionRight;
        [self.monthTableViewContainer addGestureRecognizer:swipeRightOnMonthTableView];

//        UISwipeGestureRecognizer *swipeDownOnMonthTableView             = [[UISwipeGestureRecognizer alloc]
//                                                                           initWithTarget:self
//                                                                           action:@selector(monthTableViewWasSwiped:)];
//        swipeDownOnMonthTableView.direction                             = UISwipeGestureRecognizerDirectionDown;
//        [self.monthTableViewContainer addGestureRecognizer:swipeDownOnMonthTableView];

        UISwipeGestureRecognizer *swipeLeftOnMonthTableView             = [[UISwipeGestureRecognizer alloc]
                                                                           initWithTarget:self
                                                                           action:@selector(monthTableViewWasSwiped:)];
        swipeLeftOnMonthTableView.direction                             = UISwipeGestureRecognizerDirectionLeft;
        [self.monthTableViewContainer addGestureRecognizer:swipeLeftOnMonthTableView];

//        UISwipeGestureRecognizer *swipeUpOnMonthTableView               = [[UISwipeGestureRecognizer alloc]
//                                                                           initWithTarget:self
//                                                                           action:@selector(monthTableViewWasSwiped:)];
//        swipeUpOnMonthTableView.direction                               = UISwipeGestureRecognizerDirectionUp;
//        [self.monthTableViewContainer addGestureRecognizer:swipeUpOnMonthTableView];

        UISwipeGestureRecognizer *swipeUpOniPhoneRedBar                 = [[UISwipeGestureRecognizer alloc]
                                                                           initWithTarget:self
                                                                           action:@selector(monthTableViewWasSwiped:)];
        swipeUpOniPhoneRedBar.direction                                 = UISwipeGestureRecognizerDirectionUp;
        [self.redBar addGestureRecognizer:swipeUpOniPhoneRedBar];

        UISwipeGestureRecognizer *swipeDownOniPhoneRedBar               = [[UISwipeGestureRecognizer alloc]
                                                                           initWithTarget:self
                                                                           action:@selector(monthTableViewWasSwiped:)];
        swipeDownOniPhoneRedBar.direction                               = UISwipeGestureRecognizerDirectionDown;
        [self.redBar addGestureRecognizer:swipeDownOniPhoneRedBar];
    }
}

- (void)setupNotifications
{
    // register to know when the phone is turned sideways
    [[UIDevice currentDevice] beginGeneratingDeviceOrientationNotifications];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(orientationDidChange:)
                                                 name:UIDeviceOrientationDidChangeNotification
                                               object:nil];

    // register to know when the event store changes.  When it does, we need to update calvetica alerts
    // if that preferences is enabled.
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(eventStoreChanged:)
                                                 name:CVEventStoreChangedNotification
                                               object:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(sharedSettingsChanged)
                                                 name:MYSSharedSettingsChangedNotification
                                               object:nil];

    // register to know when the user changes the system Dynamic Type (text size)
    // setting so we can re-render at the new scale without a relaunch.
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(contentSizeCategoryDidChange:)
                                                 name:UIContentSizeCategoryDidChangeNotification
                                               object:nil];
}

- (void)contentSizeCategoryDidChange:(NSNotification *)note
{
    self.weekNumberLabel.font = [UIFont systemFontOfSize:14 * CVFontScale()];
    [self reloadAfterFontScaleChange];
}

- (void)setupDefaults
{
    // if the view is not scrollable, lock it
    [self updateMonthScrollEnabled];

    // set todays day, used for reference when coming out of background
    self.todaysDate     = [[NSDate date] mt_startOfCurrentDay];;
    self.selectedDate   = self.todaysDate;

    self.monthViewPushedUpDirection = CVRootMonthViewMoveDirectionDown;
}

- (void)setupUI
{
    if (!PAD) {
        // rotate month button
        CGAffineTransform rotateTransform = CGAffineTransformRotate(CGAffineTransformIdentity, RADIANS(-90.0f));
        self.monthLabelControl.transform = rotateTransform;

        if (IS_MAC) {
            self.monthLabelControl.titleLabel.font = [UIFont systemFontOfSize:26];
            self.monthLabelControl.contentVerticalAlignment = UIControlContentVerticalAlignmentBottom;
        }
    }
    [self updateWeekdayTitleLabels];
    [self setupWeekNumberLabel];
    [self applyThemeColor];
    [self applyAccessibilityLabels];
}

- (void)applyThemeColor
{
    UIColor *themeColor = calThemeColor();
    self.redBar.backgroundColor = themeColor;

    // The bar glyphs and month/year text are otherwise fixed white, which is
    // unreadable if the user picks a light theme color. Pick black or white by
    // the theme color's luminance so the bar content stays legible.
    UIColor *foreground = [self legibleForegroundForColor:themeColor];
    if ([self.redBarPlusButton isKindOfClass:[UIButton class]]) {
        [(UIButton *)self.redBarPlusButton setTitleColor:foreground forState:UIControlStateNormal];
    }
    [self.openCalendarsButton   setTitleColor:foreground forState:UIControlStateNormal];
    [self.showViewOptionsButton setTitleColor:foreground forState:UIControlStateNormal];
    [self.monthLabelControl     setTitleColor:foreground forState:UIControlStateNormal];
    self.redBarMonthLabel.textColor = foreground;
    self.redBarYearLabel.textColor  = foreground;
}

// Returns black or white, whichever contrasts better with the given color.
- (UIColor *)legibleForegroundForColor:(UIColor *)color
{
    CGFloat r, g, b, a;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        return [UIColor whiteColor];
    }
    CGFloat luminance = (0.299f * r) + (0.587f * g) + (0.114f * b);
    return luminance > 0.6f ? [UIColor blackColor] : [UIColor whiteColor];
}

// The red-bar and view-switcher controls are drawn glyphs with no title text,
// so VoiceOver would announce them only as "button". Give each a label.
- (void)applyAccessibilityLabels
{
    self.redBarPlusButton.isAccessibilityElement = YES;
    self.redBarPlusButton.accessibilityTraits    = UIAccessibilityTraitButton;
    self.redBarPlusButton.accessibilityLabel     = NSLocalizedString(@"New event", @"Accessibility label for the add-event button");
    self.openCalendarsButton.accessibilityLabel  = NSLocalizedString(@"Calendars", @"Accessibility label for the calendars button");
    self.showViewOptionsButton.accessibilityLabel = NSLocalizedString(@"View options", @"Accessibility label for the view-options button");
    self.twoBarButton.accessibilityLabel         = NSLocalizedString(@"Day view", @"Accessibility label for the day view button");
    self.threeBarButton.accessibilityLabel       = NSLocalizedString(@"Agenda view", @"Accessibility label for the agenda view button");
    self.fourBarButton.accessibilityLabel        = NSLocalizedString(@"Week view", @"Accessibility label for the week view button");
    self.fiveBarButton.accessibilityLabel        = NSLocalizedString(@"Detailed week view", @"Accessibility label for the detailed week view button");
    self.searchButton.accessibilityLabel         = NSLocalizedString(@"Search", @"Accessibility label for the search button");
    self.settingsButton.accessibilityLabel       = NSLocalizedString(@"Settings", @"Accessibility label for the settings button");
}

- (void)setupWeekNumberLabel
{
    self.weekNumberLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.weekNumberLabel.textAlignment = NSTextAlignmentRight;
    self.weekNumberLabel.textColor = calTextColor();
    self.weekNumberLabel.backgroundColor = calBackgroundColor();
    self.weekNumberLabel.opaque = YES;
    self.weekNumberLabel.font = [UIFont systemFontOfSize:14 * CVFontScale()];
    [self.view addSubview:self.weekNumberLabel];
}

- (void)setupPermissionPromptView
{
    self.permissionPromptView = [[UIView alloc] initWithFrame:self.rootTableView.frame];
    self.permissionPromptView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.permissionPromptView.backgroundColor = calBackgroundColor();

    UILabel *label = [[UILabel alloc] init];
    label.text = @"Calvetica needs access to your calendars and reminders to display your events.";
    label.textColor = calTextColor();
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    label.font = [UIFont systemFontOfSize:17 * CVFontScale()];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [self.permissionPromptView addSubview:label];

    UIButton *grantButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [grantButton setTitle:@"Grant Access" forState:UIControlStateNormal];
    grantButton.titleLabel.font = [UIFont boldSystemFontOfSize:18 * CVFontScale()];
    [grantButton addTarget:self action:@selector(requestFullAccess) forControlEvents:UIControlEventTouchUpInside];
    grantButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.permissionPromptView addSubview:grantButton];
    [NSLayoutConstraint activateConstraints:@[
        [grantButton.centerXAnchor constraintEqualToAnchor:self.permissionPromptView.centerXAnchor],
        [grantButton.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:20],
    ]];

    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:self.permissionPromptView.centerXAnchor],
        [label.centerYAnchor constraintEqualToAnchor:self.permissionPromptView.centerYAnchor constant:-50],
        [label.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.permissionPromptView.leadingAnchor constant:32],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:self.permissionPromptView.trailingAnchor constant:-32],
    ]];

    [self.view addSubview:self.permissionPromptView];
}

- (void)requestFullAccess
{
    EKAuthorizationStatus eventStatus = [EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];
    EKAuthorizationStatus reminderStatus = [EKEventStore authorizationStatusForEntityType:EKEntityTypeReminder];

    // iOS only shows the system permission dialog while the status is "not determined".
    // Once the user has denied (or restricted) access, requesting again returns immediately
    // without any UI, so the only way to grant access "again" is via Settings.app.
    BOOL canPrompt = (eventStatus == EKAuthorizationStatusNotDetermined) || (reminderStatus == EKAuthorizationStatusNotDetermined);
    if (!canPrompt) {
        [self openAppSettings];
        return;
    }

    [self requestCalendarAccessWithCompletion:^(BOOL eventGranted) {
        [EKEventStore setPermissionGranted:eventGranted];
        if ([EKEventStore isCalendarPermissionGranted] && [EKEventStore isReminderPermissionGranted]) {
            [self rebuildPermissionPromptIfNeeded];
        } else {
            [self notifyOfNeededPermission];
        }
    }];
}

// Asks for events, then reminders, both on the main queue's store. EventKit calls
// back on a queue of its own, and sharedStore keeps a store per queue: asking for
// reminders from the callback would make (and leave behind) another store there.
// The completion runs on the main queue.
- (void)requestCalendarAccessWithCompletion:(void (^)(BOOL eventGranted))completion
{
    EKEventStore *store = [EKEventStore permissionStore];
    [store requestFullAccessToEventsWithCompletion:^(BOOL eventGranted, NSError *eventError) {
        [MTq main:^{
            [store requestFullAccessToRemindersWithCompletion:^(BOOL reminderGranted, NSError *reminderError) {
                [MTq main:^{
                    completion(eventGranted);
                }];
            }];
        }];
    }];
}

- (void)openAppSettings
{
    NSURL *url = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
    if ([[UIApplication sharedApplication] canOpenURL:url]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

- (void)rebuildPermissionPromptIfNeeded
{
    [self.permissionPromptView removeFromSuperview];
    self.permissionPromptView = nil;

    if (![EKEventStore isCalendarPermissionGranted] || ![EKEventStore isReminderPermissionGranted]) {
        [self setupPermissionPromptView];
    } else {
        self.selectedDate = self.todaysDate;
        [self refreshUIAnimated:NO];
        [self updateInboxBadge];
    }
}

- (void)updatePermissionPromptVisibility
{
    if ([EKEventStore isCalendarPermissionGranted] && [EKEventStore isReminderPermissionGranted]) {
        [self.permissionPromptView removeFromSuperview];
        self.permissionPromptView = nil;
    }
}

- (void)updateWeekNumberLabel
{
    CGFloat labelHeight = 20;
    CGFloat rightPadding = 8;

    if (!PREFS.showWeekNumbers) {
        self.weekNumberLabel.hidden = YES;
        [self updateRootTableInsets];
        return;
    }

    self.weekNumberLabel.hidden = NO;
    NSInteger weekOfYear = [self.selectedDate mt_weekOfYear];
    NSString *weekText = [NSString stringWithFormat:NSLocalizedString(@"Week %1$i",
                                                                      @"The week number of a selected date. %1$i: the week number."),
                          (int)weekOfYear];
    NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
    style.alignment = NSTextAlignmentRight;
    style.tailIndent = -rightPadding;
    self.weekNumberLabel.attributedText = [[NSAttributedString alloc] initWithString:weekText
                                                                          attributes:@{NSParagraphStyleAttributeName: style}];

    // Position at top of root table view area, full width so background covers scrolling content
    CGRect frame = CGRectMake(self.rootTableView.frame.origin.x,
                              self.rootTableView.frame.origin.y,
                              self.rootTableView.frame.size.width,
                              labelHeight);
    self.weekNumberLabel.frame = frame;

    // Add content inset so table content doesn't go behind the label
    [self updateRootTableInsets];
}

// Top: room for the week number label, when it's shown. Bottom: the list runs to
// the edge of the screen, so leave enough to scroll the last row clear of the home
// indicator. That is less than the full bottom safe area, which also allows for
// the screen's rounded corners and would leave a needlessly tall gap.
- (void)updateRootTableInsets
{
    static const CGFloat kWeekNumberLabelHeight     = 20;
    static const CGFloat kHomeIndicatorClearance    = 21;   // the indicator's top edge is 13pt up

    CGFloat top     = self.weekNumberLabel.hidden ? 0 : kWeekNumberLabelHeight;
    CGFloat bottom  = MIN(self.view.safeAreaInsets.bottom, kHomeIndicatorClearance);

    UIEdgeInsets insets = UIEdgeInsetsMake(top, 0, bottom, 0);
    if (!UIEdgeInsetsEqualToEdgeInsets(self.rootTableView.contentInset, insets)) {
        self.rootTableView.contentInset = insets;
    }
}

- (void)setUpMonthTableViewController
{
    self.monthTableViewController.delegate      = self;
    self.monthTableViewController.startDate     = [[self.todaysDate mt_dateWeeksBefore:100] mt_startOfCurrentWeek];
    self.monthTableViewController.selectedDate  = self.todaysDate;
}

- (void)setupRootTableViewController
{
    self.rootTableMode = PREFS.localRootTableViewMode;
    [self.rootTableView reloadData];
}

#pragma mark (iphone)

- (void)updateLayoutAnimated:(BOOL)animated
{
    CGFloat safeAreaTop = [self safeAreaTopHeight];
    if ([CVAppDelegate hasNotch] && safeAreaTop > 0) {
        self.weekdayTitleBar.height = safeAreaTop;
    }
    if (PAD) {
        [self.monthTableViewController updateRowHeight];
    }
    else if ([self usesSplitLayout]) {
        [self layoutSplitColumns];
    }
    else {
        [self layoutFullWidthColumns];

        // adjust layout
        NSInteger numberOfRows = [self.selectedDate numberOfCalendarRowsInCurrentMonth];
        CGFloat h = 40.0f;

        void (^animations)(void) = ^{
            // stretch day button container
            self.monthTableViewContainer.height = numberOfRows * h;
            self.redBar.height = self.monthTableViewContainer.height;
            [self layoutRedBarButtons];

            // adjust table view
            CGRect r = self.rootTableView.frame;
            r.origin.y = ((numberOfRows * h) + self.weekdayTitleBar.bounds.size.height) + 1;
            r.size.height = self.view.height - self.rootTableView.y - 1;// - self.bottomToolbar.height;
            self.rootTableView.frame = r;
        };

        void (^completion)(void) = ^{
            [self moveMonthView:self.monthViewPushedUpDirection animated:animated];
            [self updateWeekNumberLabel];
        };

        if (animated && !UIAccessibilityIsReduceMotionEnabled()) {
            [UIView animateWithDuration:0.25 animations:^{
                animations();
            } completion:^(BOOL finished) {
                completion();
            }];
        }
        else {
            animations();
            completion();
        }
    }
    [self updateWeekNumberLabel];
}

- (void)moveMonthView:(CVRootMonthViewMoveDirection)direction animated:(BOOL)animated
{
    // the month view always fills the left column in the split layout
    if ([self usesSplitLayout]) return;

	self.monthViewPushedUpDirection = direction;

	NSInteger numberOfRows = [self.selectedDate numberOfCalendarRowsInCurrentMonth];
	NSInteger rowsToHide = numberOfRows - 2;

    CGFloat h = 40.0f;

    UIView *monthTableView      = self.monthTableViewContainer;
    UITableView *rootTableView  = self.rootTableView;
    UIView *redBar              = self.redBar;

    void (^animations)(void) = ^{
        if (direction == CVRootMonthViewMoveDirectionDown) {
            redBar.y                = self.weekdayTitleBar.y + self.weekdayTitleBar.height;
            monthTableView.height   = numberOfRows * h;
        }
        else {
            redBar.y                = -(h * rowsToHide) + self.weekdayTitleBar.height;
            monthTableView.height   = 2 * h;
        }
        rootTableView.y         = monthTableView.y + monthTableView.height + 1;
        rootTableView.height    = self.view.height - rootTableView.y - 1;// - self.bottomToolbar.height;
    };

    void (^completion)(void) = ^{
        [self updateSelectionSquare:NO];
        [self updateWeekNumberLabel];
    };

    if (animated && !UIAccessibilityIsReduceMotionEnabled()) {
        BOOL isUp = direction == CVRootMonthViewMoveDirectionUp;
        [UIView mt_animateWithDuration:(isUp ? 0.3 : 0.5)
                        timingFunction:(isUp ? kMTEaseOutBack : kMTEaseOutBounce)
                               options:(MTViewAnimationOptions)UIViewAnimationOptionBeginFromCurrentState
                            animations:^{
                                animations();
                                [self updateWeekNumberLabel];
                            } completion:^{
                                completion();
                            }];
    }
    else {
        animations();
        completion();
    }
}




#pragma mark (split, wide iPhone)

- (BOOL)usesSplitLayout
{
    return !PAD && !IS_MAC && self.view.bounds.size.width >= SPLIT_LAYOUT_MIN_WIDTH;
}

- (void)updateMonthScrollEnabled
{
    self.monthTableViewController.tableView.scrollEnabled = (PAD ||
                                                             PREFS.iPhoneScrollableMonthView ||
                                                             [self usesSplitLayout]);
    [self updateMonthShading];
}

// One month fills the iPhone grid, so the selected one should be the plain one.
// The iPad and split layouts show several months and keep fixed bands.
- (void)updateMonthShading
{
    self.monthTableViewController.highlightsSelectedMonth = (!PAD && ![self usesSplitLayout]);
}

// Left column: weekday titles, red bar and a month view tall enough to show several months.
// Right column: the root table (agenda/week/day).
- (void)layoutSplitColumns
{
    CGFloat width       = self.view.bounds.size.width;
    CGFloat height      = self.view.bounds.size.height;
    CGFloat leftWidth   = floor(width / 2.0);
    CGFloat top         = self.weekdayTitleBar.y + self.weekdayTitleBar.height;

    self.monthViewPushedUpDirection = CVRootMonthViewMoveDirectionDown;

    self.weekdayTitleBar.frame          = CGRectMake(0, self.weekdayTitleBar.y, width, self.weekdayTitleBar.height);
    self.redBar.frame                   = CGRectMake(0, top, self.redBar.width, height - top);
    [self layoutRedBarButtons];
    self.monthTableViewContainer.frame  = CGRectMake(self.redBar.width - 1, top, leftWidth - self.redBar.width + 1, height - top);
    self.rootTableView.frame            = CGRectMake(leftWidth + 1, top, width - leftWidth - 1, height - top);

    [self positionWeekdayTitleLabels];
    self.weekdayLabelsRepositioned = YES;
}

- (void)layoutFullWidthColumns
{
    CGFloat width = self.view.bounds.size.width;

    self.weekdayTitleBar.frame          = CGRectMake(0, self.weekdayTitleBar.y, width, self.weekdayTitleBar.height);
    self.redBar.x                       = 0;
    self.monthTableViewContainer.x      = self.redBar.width - 1;
    self.monthTableViewContainer.width  = width - self.monthTableViewContainer.x;
    self.rootTableView.x                = 0;
    self.rootTableView.width            = width;

    // the storyboard positions are only valid until the split layout has moved them
    if (self.weekdayLabelsRepositioned) {
        [self positionWeekdayTitleLabels];
    }
}

- (void)positionWeekdayTitleLabels
{
    CGRect month        = self.monthTableViewContainer.frame;
    CGFloat columnWidth = month.size.width / 7.0;
    for (int i = 0; i < 7; i++) {
        UILabel *l = (UILabel *)[self.weekdayTitleBar viewWithTag:WEEKDAY_TITLES_OFFSET + i];
        l.center = CGPointMake(month.origin.x + (i + 0.5) * columnWidth, l.center.y);
    }
}

#pragma mark (iPad)

- (void)showWeekView
{
    [self performSegueWithIdentifier:@"WeekViewSegue" sender:self];
}

- (void)updateMonthAndDayLabels
{
    if (PAD) {
        _redBarMonthLabel.text      = [[self.selectedDate stringWithTitleOfCurrentMonthAbbreviated:NO] lowercaseString];
        _redBarYearLabel.text       = [NSString stringWithFormat:@"%lu", (unsigned long)[self.selectedDate mt_year]];
        _grayBarWeekdayLabel.text   = [[self.selectedDate stringWithTitleOfCurrentWeekDayAbbreviated:NO] lowercaseString];
        _grayBarDateLabel.text      = [[self.selectedDate stringWithMonthAndDayAbbreviated:YES] uppercaseString];

        // shift year label in red bar horizontally
        _redBarYearLabel.x          = _redBarMonthLabel.frame.origin.x + [_redBarMonthLabel sizeOfTextInLabel].width + MONTH_YEAR_TEXT_SPACING;

        // shift date label in gray bar horizontally
        _grayBarDateLabel.x         = _grayBarWeekdayLabel.frame.origin.x + [_grayBarWeekdayLabel sizeOfTextInLabel].width + MONTH_YEAR_TEXT_SPACING;
    }
    else {
        // The month name keeps its size and the year is set smaller, so the label
        // leaves more of the red bar to the buttons above it.
        NSInteger numberOfRows  = [self.selectedDate numberOfCalendarRowsInCurrentMonth];
        UILabel *monthLabel     = self.monthLabelControl.titleLabel;
        UIFont *monthFont       = [monthLabel.font fontWithSize:(IS_MAC ? 26 : 17)];
        NSString *month         = [[self.selectedDate stringWithTitleOfCurrentMonthAbbreviated:YES] uppercaseString];
        NSMutableAttributedString *title = [[NSMutableAttributedString alloc] initWithString:month
                                                                                  attributes:@{ NSFontAttributeName : monthFont }];
        if (numberOfRows != 4) {
            NSString *year = [@" " stringByAppendingString:[self.selectedDate mt_stringFromDateWithFormat:@"yyyy" localized:YES]];
            UIFont *yearFont = [monthFont fontWithSize:round(monthFont.pointSize * 0.7)];
            [title appendAttributedString:[[NSAttributedString alloc] initWithString:year
                                                                          attributes:@{ NSFontAttributeName : yearFont }]];
        }
        monthLabel.attributedText = title;
        [self layoutRedBarButtons];
    }
}


#pragma mark (Refreshing the UI)

- (void)setRootTableMode:(CVRootTableViewMode)newTableMode
{
    _rootTableMode = newTableMode;
    PREFS.localRootTableViewMode = self.rootTableMode;

    if (self.rootTableViewController != nil) {
        [self.rootTableViewController viewDidDisappear:NO];
    }

    if (self.rootTableMode == CVRootTableViewModeFull) {
        self.rootTableViewController = [CVFullDay new];
    }

    else if (self.rootTableMode == CVRootTableViewModeAgenda) {
        self.rootTableViewController = [CVWeekAgenda new];
    }

    else if (self.rootTableMode == CVRootTableViewModeWeek) {
        self.rootTableViewController = [CVWeek new];
    }

    else if (self.rootTableMode == CVRootTableViewModeDetailedWeek) {
        self.rootTableViewController = [CVDetailedWeek new];
    }
    else if (self.rootTableMode == CVRootTableViewModeCompactWeek) {
        self.rootTableViewController = [CVCompactWeek new];
    }
    else {
        self.rootTableViewController = [CVWeekAgenda new];
    }

    self.rootTableViewController.delegate       = self;
    self.rootTableViewController.selectedDate   = self.selectedDate;
    self.rootTableViewController.tableView      = self.rootTableView;
}

- (void)updateWeekdayTitleLabels
{
    // set weekday labels
    CGFloat safeAreaTop = self.view.window.safeAreaInsets.top;
    for (int i = 0; i < 7; i++) {
        UILabel *l = (UILabel *)[self.weekdayTitleBar viewWithTag:WEEKDAY_TITLES_OFFSET + i];
        BOOL abbr = CVInterfaceOrientationIsPortraitForView(self.view);
        NSString *weekDayAbbr = [[NSDate stringWithWeekDayAbbreviated:abbr forWeekdayIndex:i+1] uppercaseString];
        l.text = weekDayAbbr;
        if ([CVAppDelegate hasNotch] && safeAreaTop > 20) {
            // Position labels just below the safe area (notch/Dynamic Island)
            l.y = safeAreaTop;
        }
    }
}

- (void)reloadRootTableViewWithCompletion:(void (^)(void))completion
{
    [self.rootTableViewController reloadTableViewWithCompletion:completion];
}

- (void)scrollRootTableViewAnimated:(BOOL)animated
{
    // check whether the table view needs to scroll
    if ([self.selectedDate mt_isWithinSameDay:[NSDate date]]) {
        [self.rootTableViewController scrollToCurrentHourAnimated:animated];
    }
    [self.rootTableViewController scrollToDate:self.selectedDate animated:animated];
}

- (void)reloadMonthTableView
{
    [self.monthTableViewController reloadTableView];
}

- (void)redrawMonthTableView
{
    [self.monthTableViewController redrawVisibleCells];
}

- (void)scrollMonthTableViewAnimated:(BOOL)animated
{
    if (PAD) {
        [self.monthTableViewController scrollToRowForDate:self.selectedDate
                                                 animated:animated
                                           scrollPosition:UITableViewScrollPositionTop];
    }
    else {
        if (self.monthViewPushedUpDirection == CVRootMonthViewMoveDirectionUp && ![self usesSplitLayout]) {
            [self.monthTableViewController scrollToRowForDate:self.selectedDate
                                                     animated:animated
                                               scrollPosition:UITableViewScrollPositionTop];
        }
        else {
            [self.monthTableViewController scrollToRowForDate:[self.selectedDate mt_startOfCurrentMonth]
                                                     animated:animated
                                               scrollPosition:UITableViewScrollPositionTop];
        }
    }
}

- (void)updateSelectionSquare:(BOOL)animated
{
    [self.monthTableViewController reframeRedSelectedDaySquareAnimated:animated];
}

- (void)reloadMonthTableViewRowsForEvent:(EKEvent *)event
{
	NSInteger daysDuration = [event.endingDate mt_daysSinceDate:event.startingDate];
	for (NSInteger i = 0; i <= daysDuration; i++) {
		[self.monthTableViewController reloadRowForDate:[event.startingDate mt_dateDaysAfter:i]];
	}
}

- (void)refreshUIBasedOnChangedSettings
{
    NSArray *changedSettings = [[CVSharedSettings sharedSettings] changedPropertyNames];

    if ([changedSettings containsObject:@"remindersEnabled"]) {
        [self redrawMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"timezoneSupportEnabled"] ||
        [changedSettings containsObject:@"timeZoneName"])
    {
        if (PREFS.timeZoneName) {
            [NSDate mt_setTimeZone:[NSTimeZone timeZoneWithName:PREFS.timeZoneName]];
        }
    }

    if ([changedSettings containsObject:@"twentyFourHourFormat"]) {
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"dotsOnlyMonthView"]) {
        [self redrawMonthTableView];
    }

    if ([changedSettings containsObject:@"iPhoneScrollableMonthView"]) {
        [self updateMonthScrollEnabled];
    }

    if ([changedSettings containsObject:@"showDurationOnReadOnlyEvents"]) {
        [self redrawMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"hiddenEventCalendarIdentifiers"]) {
        [self redrawMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"customCalendarColors"]) {
        [self redrawMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"customCalendarColors"]) {
        [self redrawMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"weekStartsOnWeekday"]) {
        [NSDate mt_setFirstDayOfWeek:PREFS.weekStartsOnWeekday];
        [self.monthTableViewController resetStartDate];
        [self reloadMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
        [self updateWeekdayTitleLabels];
    }

    if ([changedSettings containsObject:@"dayStartHour"] ||
        [changedSettings containsObject:@"dayEndHour"])
    {
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"eventDetailsSubtitleTextPriority"]) {
        [self reloadRootTableViewWithCompletion:nil];
    }

    if ([changedSettings containsObject:@"showWeekNumbers"]) {
        [self updateWeekNumberLabel];
    }

    if ([changedSettings containsObject:@"themeColorString"]) {
        [self applyThemeColor];
        [self redrawMonthTableView];
        [self reloadRootTableViewWithCompletion:nil];
    }
}




#pragma mark (misc)

- (void)showQuickAddWithDefault:(BOOL)def
                   durationMode:(BOOL)dur
                           date:(NSDate *)date
                          title:(NSString *)title
                           view:(UIView *)view
{
    if (PAD) {
        CVQuickAddViewController *quickAddViewController = [[CVQuickAddViewController alloc] init];
        quickAddViewController.defaultTitle     = title;
        quickAddViewController.delegate         = self;
        quickAddViewController.startDate        = date;
        quickAddViewController.isDurationMode   = dur;

        // if showing up by the plus button
        if (view == self.redBarPlusButton) {
            quickAddViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideBottom;
            quickAddViewController.popoverArrowDirection = CVPopoverArrowDirectionTopMiddle;
        }

        // if pointing to a row in the root table
        else if (def) {
            quickAddViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideLeft;
            quickAddViewController.popoverArrowDirection = (CVPopoverArrowDirectionRightTop |
                                                            CVPopoverArrowDirectionRightMiddle |
                                                            CVPopoverArrowDirectionRightBottom);
        }

        // if pointing at the middle of a day button (because the user long pressed on a day button)
        else {
            quickAddViewController.attachPopoverArrowToSide = CVPopoverModalAttachToSideCenter;
            quickAddViewController.popoverArrowDirection = (CVPopoverArrowDirectionLeftMiddle |
                                                            CVPopoverArrowDirectionTopMiddle);
        }

        // resize view so that it doesn't have the black space at the bottom
        CGRect f = quickAddViewController.view.frame;
        f.size.height -= IPHONE_KEYBOARD_PORTRAIT_HEIGHT;
        [quickAddViewController.view setFrame:f];

        [self presentPopoverModalViewController:quickAddViewController forView:view animated:YES];

        if (def) {
            [quickAddViewController displayDefault];
        }
    }
    else {
        CVQuickAddViewController *quickAddViewController = [[CVQuickAddViewController alloc] init];
        quickAddViewController.defaultTitle     = title;
        quickAddViewController.delegate         = self;
        quickAddViewController.startDate        = date;
        quickAddViewController.isDurationMode   = dur;
        [self presentFullScreenModalViewController:quickAddViewController animated:YES];
        if (def) {
            [quickAddViewController displayDefault];
        }
    }
}

- (void)openSettingsWithCompletionHandler:(void(^)(UINavigationController *settingsNavController))handler
{
	UIStoryboard *settingsStoryboard = [UIStoryboard storyboardWithName:@"Settings" bundle:nil];
	UINavigationController *navController = [settingsStoryboard instantiateInitialViewController];

	if (PAD) {
		navController.modalPresentationStyle = UIModalPresentationFormSheet;
		navController.modalTransitionStyle = UIModalTransitionStyleCoverVertical;
		[self presentViewController:navController animated:YES completion:^{
			if (handler) handler(navController);
		}];
	}
	else
		[self presentViewController:navController animated:YES completion:^{
			if (handler) handler(navController);
		}];
}

- (void)notifyOfNeededPermission
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"We need permission!"
                                                                    message:(@"This app can't function unless you give it permission "
                                                                             @"to access your calendars: Go to Settings.app > "
                                                                             @"Privacy > Calendars/Reminders and make sure Calvetica is ON")
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Open Settings" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self openAppSettings];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)updateInboxBadge
{
    // A serial queue of its own: EKEventStore's sharedStore keeps one store per queue
    // label, and every thread of a global queue shares its label, so overlapping
    // badge jobs there would use one store from several threads at once.
    static dispatch_queue_t badgeQueue;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        badgeQueue = dispatch_queue_create("com.westaydesign.calvetica.inbox-badge", DISPATCH_QUEUE_SERIAL);
    });
    dispatch_async(badgeQueue, ^{
        NSInteger count = 0;
        if ([EKEventStore isPermissionGranted]) {
            // This queue has a store of its own, and the refresh timer only ever
            // reaches the main queue's, so the badge has to refresh it here or it
            // counts against a calendar list that never updates.
            [EKEventStore refreshSourcesForCurrentQueue];

            NSDate *now = [NSDate date];
            NSDate *oneYearFromNow = [now mt_dateYearsAfter:1];
            NSArray *events = [[EKEventStore eventsFromDate:now toDate:oneYearFromNow forActiveCalendars:NO]
                               filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(EKEvent *event, NSDictionary *bindings) {
                // Birthdays, holidays and other subscribed feeds are system generated, never inbox items
                return !event.calendar.isSystemGenerated;
            }]];
            NSDate *lastViewed = [[NSUserDefaults standardUserDefaults] objectForKey:@"lastInboxViewedDate"];

            NSMutableSet *pendingIdentifiers = [NSMutableSet set];

            // Pending invitations always count (need a response)
            for (EKEvent *event in events) {
                if (event.organizer.isCurrentUser) continue;
                for (EKParticipant *attendee in event.attendees) {
                    if (attendee.isCurrentUser && attendee.participantStatus == EKParticipantStatusPending) {
                        count++;
                        if (event.eventIdentifier) [pendingIdentifiers addObject:event.eventIdentifier];
                        break;
                    }
                }
            }

            // Recently added events only count if unseen
            NSDate *recentCutoff = [now mt_dateDaysBefore:14];
            for (EKEvent *event in events) {
                if (event.eventIdentifier && [pendingIdentifiers containsObject:event.eventIdentifier]) continue;
                if (!event.creationDate || [event.creationDate compare:recentCutoff] == NSOrderedAscending) continue;
                if (event.organizer.isCurrentUser) continue;
                if ([EKEvent isSelfCreatedEvent:event]) continue;
                if (lastViewed && [event.creationDate compare:lastViewed] != NSOrderedDescending) continue;
                count++;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.pendingInboxCount = count;
            self.inboxBadge.hidden = (count == 0 || !PREFS.showInboxBadge);
        });
    });
}

// The three red bar buttons were 40pt squares stacked 35pt apart, so their touch
// areas overlapped. Each gets its own full-width slot instead, as close to 44pt
// tall as the bar leaves room for above the rotated month label.
- (void)layoutRedBarButtons
{
    if (PAD || !self.redBar) return;

    // The month label is rotated to read upwards from the bottom of the bar, and
    // its text runs past the top of its control: leave what the text really takes.
    UILabel *monthLabel         = self.monthLabelControl.titleLabel;
    CGFloat monthTextLength     = ceil(monthLabel.attributedText.size.width);
    CGFloat monthTextBottom     = CGRectGetMaxY(self.monthLabelControl.frame) - monthLabel.x;
    CGFloat available           = monthTextBottom - monthTextLength - 4;
    CGFloat slotHeight          = MAX(30, MIN(44, floor(available / 3.0)));

    NSInteger slot = 0;
    for (UIView *button in @[self.openCalendarsButton, self.showViewOptionsButton, self.redBarPlusButton]) {
        button.frame = CGRectMake(0, slot * slotHeight, self.redBar.width, slotHeight);
        slot++;
    }

    self.inboxBadge.frame = [self inboxBadgeFrame];
}

- (CGRect)inboxBadgeFrame
{
    CGFloat badgeSize = 8;
    CGRect buttonFrame = self.showViewOptionsButton.frame;
    return CGRectMake(CGRectGetMaxX(buttonFrame) - badgeSize - 3,
                      buttonFrame.origin.y + 4,
                      badgeSize, badgeSize);
}

- (void)setupInboxBadge
{
    CGFloat badgeSize = 8;
    CGRect badgeFrame = [self inboxBadgeFrame];
    UIView *badge = [[UIView alloc] initWithFrame:badgeFrame];
    badge.backgroundColor = [UIColor whiteColor];
    badge.layer.cornerRadius = badgeSize / 2;
    badge.hidden = YES;
    badge.userInteractionEnabled = NO;
    [self.showViewOptionsButton.superview addSubview:badge];
    self.inboxBadge = badge;
}

- (void)openInbox
{
    CVInboxViewController *inboxVC = [[CVInboxViewController alloc] initWithStyle:UITableViewStyleGrouped];
    UINavigationController *navController = [[UINavigationController alloc] initWithRootViewController:inboxVC];

    if (PAD) {
        navController.modalPresentationStyle = UIModalPresentationFormSheet;
    }

    inboxVC.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                            target:self
                                                                                            action:@selector(dismissInbox)];
    [self presentViewController:navController animated:YES completion:nil];
}

- (void)dismissInbox
{
    [self dismissViewControllerAnimated:YES completion:^{
        [self updateInboxBadge];
    }];
}

- (void)openSearch
{
    if (PAD) {
        CVSearchViewController *searchViewController = [[CVSearchViewController alloc] init];
        searchViewController.delegate = self;
        [self presentPopoverModalViewController:searchViewController
                                        forView:self.monthLabelControl
                                       animated:YES];
    }
    else {
        [self performSegueWithIdentifier:@"SearchSegue" sender:self];
    }
}


#pragma mark - Key Commands (Mac)

- (NSArray<UIKeyCommand *> *)keyCommands
{
    if (!IS_MAC) return @[];
    return @[
        [UIKeyCommand keyCommandWithInput:@"+" modifierFlags:UIKeyModifierCommand action:@selector(increaseFontScale:) discoverabilityTitle:@"Increase Font Size"],
        [UIKeyCommand keyCommandWithInput:@"=" modifierFlags:UIKeyModifierCommand action:@selector(increaseFontScale:) discoverabilityTitle:@"Increase Font Size"],
        [UIKeyCommand keyCommandWithInput:@"-" modifierFlags:UIKeyModifierCommand action:@selector(decreaseFontScale:) discoverabilityTitle:@"Decrease Font Size"],
    ];
}

- (void)increaseFontScale:(UIKeyCommand *)sender
{
    float scale = PREFS.fontScale;
    scale = fminf(scale + 0.1f, 3.0f);
    PREFS.fontScale = scale;
    [self reloadAfterFontScaleChange];
}

- (void)decreaseFontScale:(UIKeyCommand *)sender
{
    float scale = PREFS.fontScale;
    scale = fmaxf(scale - 0.1f, 0.5f);
    PREFS.fontScale = scale;
    [self reloadAfterFontScaleChange];
}

- (void)reloadAfterFontScaleChange
{
    [self.monthTableViewController reloadTableView];
    [self.rootTableView reloadData];
    [self.monthTableViewController ensureSelectedDayVisible];
    [self updateSelectionSquare:NO];
}

@end

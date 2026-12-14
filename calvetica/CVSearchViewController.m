//
//  CVSearchViewController_iPhone.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVSearchViewController.h"
#import "UIActivityIndicatorView+Utilities.h"
#import "CVSearchScopePopoverController.h"
#import "CVEventCell.h"



// what the search screen lists before anything is typed
#define UPCOMING_EVENTS_DAYS    30
#define UPCOMING_EVENTS_MAX     25
#define UPCOMING_HEADER_HEIGHT  30.0f

@interface CVSearchViewController ()
@property (nonatomic, weak  ) IBOutlet UITableView                *tableView;
@property (nonatomic, weak  ) IBOutlet CVTextField                *searchTextField;
@property (nonatomic, strong)          NSMutableArray             *results;
@property (nonatomic, weak  ) IBOutlet UIActivityIndicatorView    *activityIndicator;
@property (nonatomic, copy  )          NSString                   *currentSearchText;
@property (nonatomic, assign)          CVSearchScopePopoverOption searchScope;
@property (nonatomic, assign)          BOOL                       showingUpcomingEvents;
@property (nonatomic, strong)          UILabel                    *messageLabel;
@end



@implementation CVSearchViewController

- (void)dealloc
{
    self.tableView.delegate         = nil;
    self.tableView.dataSource       = nil;
    self.searchTextField.delegate   = nil;
}

- (void)setSearchScope:(CVSearchScopePopoverOption)newSearchScope
{
	_searchScope = newSearchScope;
	[self searchForText:_searchTextField.text];
}





#pragma mark - Constructor

- (instancetype)init 
{
    self = [super init];
    if (self) {
        self.results = [NSMutableArray array];
		_searchScope = CVSearchScopePopoverOption6Months;
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];

    // Enable dark mode support
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.tableView.backgroundColor = UIColor.systemBackgroundColor;

    // Configure search text field for dark mode
    self.searchTextField.textColor = UIColor.labelColor;
    self.searchTextField.backgroundColor = UIColor.secondarySystemBackgroundColor;

    // shown in place of the list when there is nothing to list; near the top, so
    // the keyboard doesn't cover it
    UIView *messageView                 = [[UIView alloc] initWithFrame:self.tableView.bounds];
    self.messageLabel                   = [[UILabel alloc] initWithFrame:CGRectMake(16, 32, messageView.bounds.size.width - 32, 44)];
    self.messageLabel.autoresizingMask  = UIViewAutoresizingFlexibleWidth;
    self.messageLabel.textAlignment     = NSTextAlignmentCenter;
    self.messageLabel.numberOfLines     = 2;
    self.messageLabel.font              = [UIFont systemFontOfSize:15];
    self.messageLabel.textColor         = UIColor.secondaryLabelColor;
    [messageView addSubview:self.messageLabel];
    self.tableView.backgroundView       = messageView;

    // start with what's coming up instead of a blank page
    [self showUpcomingEvents];
}

- (void)viewDidAppear:(BOOL)animated 
{
    [super viewDidAppear:animated];
    [_searchTextField becomeFirstResponder];
}

- (void)viewWillDisappear:(BOOL)animated 
{
    if ([self.searchTextField isFirstResponder]) {
        [_searchTextField resignFirstResponder];
    }
    [super viewWillDisappear:animated];
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations
{
    return UIInterfaceOrientationMaskPortrait;
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}




#pragma mark - Methods

- (void)searchForText:(NSString *)text 
{
	// this value will get retained but not copied so it could change before the block start executing
    self.currentSearchText = text;
	
	// with nothing to search for, go back to listing what's coming up
    if ([self isBlankSearchText:text]) {
        [self showUpcomingEvents];
        return;
    }
    
    // Wait to see if the user is done typing. A delayed dispatch, not a sleep: MTq def
    // runs on the calling thread, so sleeping there froze the keyboard on every
    // keystroke, and no newer keystroke could arrive to cancel the search.
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        if (![self.currentSearchText isEqualToString:text]) {
            return;
        }
        
        // start spinner
        [MTq main:^{
            [self->_activityIndicator startAnimating];
        }];
		
		// set the start and end dates
		NSDate *startDate;
		NSDate *endDate;
		if (self->_searchScope == CVSearchScopePopoverOption3Months) {
			startDate = [[NSDate date] mt_dateMonthsBefore:3];
			endDate = [[NSDate date] mt_dateMonthsAfter:3];
		}
		
		else if (self->_searchScope == CVSearchScopePopoverOption6Months) {
			startDate = [[NSDate date] mt_dateMonthsBefore:6];
			endDate = [[NSDate date] mt_dateMonthsAfter:6];
		}
		
		else if (self->_searchScope == CVSearchScopePopoverOption1Year) {
			startDate = [[NSDate date] mt_dateYearsBefore:1];
			endDate = [[NSDate date] mt_dateYearsAfter:1];
		}
		
		else if (self->_searchScope == CVSearchScopePopoverOption5Years) {
			startDate = [[NSDate date] mt_dateYearsBefore:5];
			endDate = [[NSDate date] mt_dateYearsAfter:5];
		}
		
		else {
			startDate = [[NSDate date] mt_dateYearsBefore:25];
			endDate = [[NSDate date] mt_dateYearsAfter:25];
		}
        
        // fetch the events
        NSMutableArray *events = [NSMutableArray arrayWithArray:[EKEventStore eventsSearchedWithText:text startDate:startDate endDate:endDate forActiveCalendars:YES]];
        
        
        // sort the dates so that those that start first will appear first
		NSDate *rightNow = [NSDate date];
        [events sortUsingComparator:(NSComparator)^(id obj1, id obj2){
            EKEvent *e1 = obj1;
            EKEvent *e2 = obj2;
            return CVABS([e1.startingDate timeIntervalSinceDate:rightNow]) < CVABS([e2.startingDate timeIntervalSinceDate:rightNow]) ? NSOrderedAscending : NSOrderedDescending;
        }];
        
        
        // update the table with our new event or cell
        [MTq main:^{
			// don't try to display the data if the search string has changed by the time this finished loading
			if (![self.currentSearchText isEqualToString:text]) {
				return;
			}
            
            // replace the old data holder array with the one we just generated
            self.results = events;
            self.showingUpcomingEvents = NO;

            [self.tableView reloadData];
            [self updateMessage];

            [self->_activityIndicator stopAnimating];
        }];
    });
}

- (BOOL)isBlankSearchText:(NSString *)text
{
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length == 0;
}

// The empty state: the next events from now, soonest first.
- (void)showUpcomingEvents
{
    [MTq def:^{
        NSDate *now         = [NSDate date];
        NSArray *events     = [EKEventStore eventsFromDate:now
                                                    toDate:[now mt_dateDaysAfter:UPCOMING_EVENTS_DAYS]
                                        forActiveCalendars:YES];
        events = [events sortedArrayUsingComparator:^NSComparisonResult(EKEvent *e1, EKEvent *e2) {
            return [e1.startingDate compare:e2.startingDate];
        }];
        if (events.count > UPCOMING_EVENTS_MAX) {
            events = [events subarrayWithRange:NSMakeRange(0, UPCOMING_EVENTS_MAX)];
        }

        [MTq main:^{
            // a search was typed while this was loading
            if (![self isBlankSearchText:self.currentSearchText]) return;

            self.results = [events mutableCopy];
            self.showingUpcomingEvents = YES;

            [self.tableView reloadData];
            [self updateMessage];

            [self->_activityIndicator stopAnimating];
        }];
    }];
}

- (void)updateMessage
{
    if (self.results.count > 0) {
        self.messageLabel.text = nil;
    }
    else if (self.showingUpcomingEvents) {
        self.messageLabel.text = NSLocalizedString(@"No upcoming events", @"Search screen, before searching, when the coming weeks are empty");
    }
    else {
        self.messageLabel.text = NSLocalizedString(@"No events found", @"Search screen, when a search has no results");
    }
}




#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView 
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section 
{
    return _results.count;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)indexPath 
{
    CVSearchEventCell *cell = [CVSearchEventCell cellForTableView:tv];
    EKEvent *event = [_results objectAtIndex:indexPath.row];
    
    cell.delegate = self;
    [cell setEvent:event searchText:(self.showingUpcomingEvents ? nil : self.currentSearchText)];
    
    return cell;
}




#pragma mark - Table View Delegate

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section
{
    return (self.showingUpcomingEvents && self.results.count > 0) ? UPCOMING_HEADER_HEIGHT : 0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section
{
    if (!(self.showingUpcomingEvents && self.results.count > 0)) return nil;

    UIView *header              = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, UPCOMING_HEADER_HEIGHT)];
    header.backgroundColor      = UIColor.systemBackgroundColor;

    UILabel *label              = [[UILabel alloc] initWithFrame:CGRectInset(header.bounds, 12, 0)];
    label.autoresizingMask      = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    label.font                  = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    label.textColor             = UIColor.secondaryLabelColor;
    label.text                  = [NSLocalizedString(@"Upcoming", @"Search screen, heading of the events listed before searching") uppercaseString];
    [header addSubview:label];

    return header;
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath
{
    // Enable dark mode support for cells
    cell.backgroundColor = UIColor.systemBackgroundColor;
    cell.contentView.backgroundColor = UIColor.systemBackgroundColor;

    // Update label colors for dark mode
    if ([cell isKindOfClass:[CVSearchEventCell class]]) {
        CVSearchEventCell *searchCell = (CVSearchEventCell *)cell;
        searchCell.redSubtitleLabel.textColor = UIColor.secondaryLabelColor;
    }
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView 
{
    [_searchTextField resignFirstResponder];
}





#pragma mark - UITextFieldDelegate

- (BOOL)textField:(UITextField *)textField shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)string 
{
        
    // this value will get copied into the block
    NSString *text = [textField.text stringByReplacingCharactersInRange:range withString:string];
    
	[self searchForText:text];
    
    return YES;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField 
{
    // this value will get copied into the block
    NSString *text = textField.text;
    
	[self searchForText:text];
    
    return YES;
}



#pragma mark - Actions

- (IBAction)closeButtonWasTapped:(id)sender 
{
    [self.delegate searchViewController:self didFinishWithResult:CVSearchViewControllerResultFinished];
}

- (IBAction)gearButtonWasTapped:(id)sender 
{
	[_searchTextField resignFirstResponder];
	CVSearchScopePopoverController *scopePopover = [[CVSearchScopePopoverController alloc] init];
    scopePopover.delegate = self;
    scopePopover.currentScope = _searchScope;
    scopePopover.popoverBackdropColor = calTertiaryText();
    scopePopover.popoverArrowDirection = CVPopoverArrowDirectionTopLeft;
    [self presentPopoverModalViewController:scopePopover forView:sender animated:YES];
}




#pragma mark - CVSearchEventCellDelegate

- (void)searchCellWasTapped:(CVSearchEventCell *)cell 
{
    [_searchTextField resignFirstResponder];
    [self.delegate searchViewController:self tappedCell:cell];
}



#pragma mark - CVSearchScopePopoverControllerDelegate

- (void)searchScopeController:(CVSearchScopePopoverController *)controller didSelectOption:(CVSearchScopePopoverOption)option 
{
	[self dismissPopoverModalViewControllerAnimated:YES];
	[_searchTextField becomeFirstResponder];
	self.searchScope = option;
}

- (void)searchScopeControllerDidRequestToClose:(CVSearchScopePopoverController *)controller 
{
	[self dismissPopoverModalViewControllerAnimated:YES];
	[_searchTextField becomeFirstResponder];
}



#pragma mark - CVModalProtocal

- (void)modalBackdropWasTouched
{
    [_delegate searchViewController:self didFinishWithResult:CVSearchViewControllerResultFinished];
}




@end

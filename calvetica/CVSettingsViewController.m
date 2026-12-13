//
//  CVSettingsViewController.m
//  calvetica
//
//  Created by Adam Kirk on 9/22/12.
//
//

#import "CVSettingsViewController.h"
#import "CVTimeZoneViewController.h"
#import "colors.h"


@interface CVSettingsViewController () <CVTimeZoneViewControllerDelegate>
@property (nonatomic, weak) IBOutlet UISwitch *syncSettingsOveriCloudSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *askForCalendarSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *showRemindersSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *twentyFourHourFormatSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *dotsOnlyMonthViewSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *scrollingMonthSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *durationBarReadOnlySwitch;
@property (nonatomic, weak) IBOutlet UISwitch *showWeekNumbersSwitch;
@property (nonatomic, weak) IBOutlet UISwitch *showInboxBadgeSwitch;
@end




@implementation CVSettingsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    // Fix transparent navigation bar in iOS 15+
    if (@available(iOS 15.0, *)) {
        UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
        [appearance configureWithOpaqueBackground];
        self.navigationController.navigationBar.standardAppearance = appearance;
        self.navigationController.navigationBar.scrollEdgeAppearance = appearance;
    }

    // Enable dark mode support
    self.tableView.backgroundColor = UIColor.systemGroupedBackgroundColor;

    // Tint the shared nav bar (Done button and pushed sub-screens) with the theme.
    self.navigationController.navigationBar.tintColor = calThemeColor();

    self.syncSettingsOveriCloudSwitch.on    = PREFS.syncSettingsWithiCloud;
    self.askForCalendarSwitch.on            = PREFS.alwaysAskForCalendar;
    self.showRemindersSwitch.on             = PREFS.remindersEnabled;
    self.twentyFourHourFormatSwitch.on      = PREFS.twentyFourHourFormat;
    self.dotsOnlyMonthViewSwitch.on         = PREFS.dotsOnlyMonthView;
    self.scrollingMonthSwitch.on            = PREFS.iPhoneScrollableMonthView;
    self.durationBarReadOnlySwitch.on       = PREFS.showDurationOnReadOnlyEvents;
    self.showWeekNumbersSwitch.on           = PREFS.showWeekNumbers;
    self.showInboxBadgeSwitch.on            = PREFS.showInboxBadge;
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    // Refresh after the user changes the theme in the Theme Color sub-screen.
    self.navigationController.navigationBar.tintColor = calThemeColor();
}

- (void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender
{
    if ([segue.identifier isEqualToString:@"TimeZoneSegue"]) {
        CVTimeZoneViewController *controller    = [segue destinationViewController];
        controller.delegate                     = self;
        NSTimeZone *tz                          = PREFS.timeZoneName ? [NSTimeZone timeZoneWithName:PREFS.timeZoneName] : nil;
        controller.selectedTimeZone             = PREFS.timezoneSupportEnabled ? tz : nil;
    }
}




#pragma mark - Actions

- (IBAction)syncSettingsOveriCloudWasFlipped:(UISwitch *)sender
{
    PREFS.syncSettingsWithiCloud = sender.isOn;
    if (sender.isOn) {
        [[CVSharedSettings sharedSettings] pushLocalToiCloud];
    }
}

- (IBAction)askForCalendarWasFlipped:(UISwitch *)sender
{
    PREFS.alwaysAskForCalendar = sender.isOn;
}

- (IBAction)showRemindersWasFlipped:(UISwitch *)sender
{
    PREFS.remindersEnabled = sender.isOn;
}

- (IBAction)twentyFourHourFormatWasFlipped:(UISwitch *)sender
{
    PREFS.twentyFourHourFormat = sender.isOn;
}

- (IBAction)dotsOnlyMonthViewFlipped:(UISwitch *)sender
{
    PREFS.dotsOnlyMonthView = sender.isOn;
}

- (IBAction)scrollingMonthFlipped:(UISwitch *)sender
{
    PREFS.iPhoneScrollableMonthView = sender.isOn;
}

- (IBAction)durationBarReadOnlyFlipped:(UISwitch *)sender
{
    PREFS.showDurationOnReadOnlyEvents = sender.isOn;
}

- (IBAction)showWeekNumbersFlipped:(UISwitch *)sender
{
    PREFS.showWeekNumbers = sender.isOn;
}

- (IBAction)showInboxBadgeFlipped:(UISwitch *)sender
{
    PREFS.showInboxBadge = sender.isOn;
}



#pragma mark - DELEGATE Table View

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath
{
    // Enable dark mode support for cells
    cell.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    cell.textLabel.textColor = UIColor.labelColor;
    cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;

    // Fix custom label subviews in cell content
    for (UIView *subview in [cell.contentView.subviews copy]) {
        if ([subview isKindOfClass:[UILabel class]]) {
            UILabel *label = (UILabel *)subview;
            label.textColor = UIColor.labelColor;
        }
        else if ([subview isKindOfClass:[UISwitch class]]) {
            // The storyboard pins switches at a fixed x for a 414pt-wide cell, which
            // clips them on narrower screens and with wider system switches. As the
            // accessory view, the cell keeps them inside its trailing margin.
            [subview removeFromSuperview];
            subview.translatesAutoresizingMaskIntoConstraints = YES;
            [subview sizeToFit];
            cell.accessoryView = subview;
        }
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == [tableView numberOfSections] - 1) {
        NSString *appVersion = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleShortVersionString"];
        return [NSString stringWithFormat:@"App Version: %@", appVersion];
    }
    return nil;
}



#pragma mark - DELEGATE time zone view controller

- (void)timeZoneViewController:(CVTimeZoneViewController *)controller didSelectTimeZone:(NSTimeZone *)timeZone
{
    PREFS.timeZoneName = timeZone.name;
    [NSDate mt_setTimeZone:timeZone];
}

- (void)timeZoneViewController:(CVTimeZoneViewController *)controller didToggleSupportOn:(BOOL)isOn
{
    PREFS.timezoneSupportEnabled = isOn;
    if (isOn && PREFS.timeZoneName) {
        [NSDate mt_setTimeZone:[NSTimeZone timeZoneWithName:PREFS.timeZoneName]];
    }
    else {
        [NSDate mt_setTimeZone:[NSTimeZone systemTimeZone]];
    }
}


@end

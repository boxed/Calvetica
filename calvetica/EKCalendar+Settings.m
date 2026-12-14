//
//  EKCalendar+Settings.m
//  calvetica
//
//  Created by Adam Kirk on 11/5/13.
//
//

#import "EKCalendar+Settings.h"
#import "UIColor+Serialization.h"


@implementation EKCalendar (Settings)

- (BOOL)cv_isHidden
{
    return [PREFS.hiddenEventCalendarIdentifiers containsObject:self.calendarExternalIdentifier];
}

- (void)cv_setHidden:(BOOL)hide
{
    // nil for some calendars, and collections throw on nil
    NSString *identifier = self.calendarExternalIdentifier;
    if (!identifier) return;
    NSMutableArray *hiddenCalendarIdentifiers = [PREFS.hiddenEventCalendarIdentifiers mutableCopy] ?: [NSMutableArray array];
    [hiddenCalendarIdentifiers removeObject:identifier];
    if (hide) {
        [hiddenCalendarIdentifiers addObject:identifier];
    }
    PREFS.hiddenEventCalendarIdentifiers = [hiddenCalendarIdentifiers copy];
}

- (UIColor *)customColor
{
    NSString *colorString = PREFS.customCalendarColors[self.calendarExternalIdentifier];
    UIColor *custom = [UIColor colorFromString:colorString];
    if (custom) {
        return custom;
    }
    return [UIColor colorWithCGColor:self.CGColor];
}

- (void)setCustomColor:(UIColor *)color
{
    // nil for some calendars, and collections throw on a nil key
    NSString *identifier = self.calendarExternalIdentifier;
    if (!identifier) return;
    NSMutableDictionary *calendarsDict  = [PREFS.customCalendarColors mutableCopy] ?: [NSMutableDictionary dictionary];
    calendarsDict[identifier]           = [color stringValue];
    PREFS.customCalendarColors          = [calendarsDict copy];
}


@end

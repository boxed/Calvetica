//
//  EKReminder+Sorting.m
//  calvetica
//
//  Created by Adam Kirk on 10/16/13.
//
//

#import "EKReminder+Sorting.h"

@implementation EKReminder (Sorting)

- (NSComparisonResult)compareWithReminder:(EKReminder *)reminder
{
    NSComparisonResult result = [self.cv_dueDate compare:reminder.cv_dueDate];

    if (result != NSOrderedSame) {
        return result;
    }

    if (self.cv_isAllDay != reminder.cv_isAllDay) {
        return self.cv_isAllDay ? NSOrderedAscending : NSOrderedDescending;
    }

    else if (self.cv_isAllDay && reminder.cv_isAllDay) {
        return [self.mys_title localizedCaseInsensitiveCompare:reminder.mys_title];
    }

    return NSOrderedSame;
}

@end

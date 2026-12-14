//
//  EKEventStore+Reminders.m
//  calvetica
//
//  Created by Adam Kirk on 11/5/13.
//
//

#import "EKEventStore+Reminders.h"


static NSArray *__allReminders = nil;


@implementation EKEventStore (Reminders)

- (BOOL)remindersFromDate:(NSDate *)fromDate
                   toDate:(NSDate *)toDate
                calendars:(NSArray *)calendars
                  options:(MYSEKEventStoreReminderFetchOptions)options
               completion:(void (^)(NSArray *reminders))completion
{
    if (![EKEventStore isPermissionGranted]) return YES;
    return [self fetchAllRemindersInCalendars:calendars completion:^(NSArray *allReminders) {
        allReminders = [allReminders filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(EKReminder *reminder,
                                                                                                       NSDictionary *bindings) {
            if ((options & MYSEKEventStoreReminderFetchOptionsExcludeCompleted) && reminder.completed) {
                return NO;
            }
            if (reminder.cv_isFloating) {
                return !(options & MYSEKEventStoreReminderFetchOptionsExcludeFloating);
            }
            return [reminder occursBetweenDate:fromDate date:toDate];
        }]];
        if (completion) completion(allReminders ?: @[]);
    }];
}

- (void)clearRemindersCache
{
    [self clearRemindersCacheAndReloadWithCompletion:nil];
}

- (void)clearRemindersCacheAndReloadWithCompletion:(void (^)(void))completion
{
    [[EKEventStore sharedRemindersFetchingLock] lock];
    __allReminders = nil;
    [[EKEventStore sharedRemindersFetchingLock] unlock];
    if (completion) {
        [MTq def:^{
            [self fetchAllRemindersInCalendars:nil completion:^(NSArray *allReminders) {
                completion();
            }];
        }];
    }
}





#pragma mark - Private

/**
 * Returns YES if it is able to return immediate with cached reminders. Otherwise NO.
 */
- (BOOL)fetchAllRemindersInCalendars:(NSArray *)calendars completion:(void (^)(NSArray *allReminders))completion
{
    // The lock only guards the cache itself. Holding it while a completion runs, or
    // while EventKit is asked, deadlocks as soon as a completion reaches back in here.
    NSLock *lock = [EKEventStore sharedRemindersFetchingLock];
    [lock lock];
    NSArray *remindersCache = [__allReminders copy];
    if (!remindersCache) {
        // callers in the meantime get an empty list rather than starting fetches of their own
        __allReminders = @[];
    }
    [lock unlock];

    if (remindersCache) {
        if (completion) completion(remindersCache);
        return YES;
    }

    NSPredicate *predicate = [[EKEventStore sharedStore] predicateForRemindersInCalendars:calendars];
    [self fetchRemindersMatchingPredicate:predicate completion:^(NSArray *reminders) {
        // EventKit calls back on a queue of its own, and the completions update views
        // and view state: hand the result over on the main queue, like a cached one.
        dispatch_async(dispatch_get_main_queue(), ^{
            [lock lock];
            __allReminders = [reminders copy];
            [lock unlock];
            if (completion) completion(reminders);
        });
    }];
    return NO;
}

+ (NSLock *)sharedRemindersFetchingLock
{
    static NSLock *lock = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        lock = [NSLock new];
    });
    return lock;
}

@end

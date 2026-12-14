//
//  EKReminder+Dates.h
//  calvetica
//
//  Created by Adam Kirk on 10/16/13.
//
//

#import <EventKit/EventKit.h>

NS_ASSUME_NONNULL_BEGIN


@interface EKReminder (Dates)
@property (nonatomic, strong                   ) NSDate *startDate;
// Prefixed: EventKit has private EKReminder dueDate/allDay/floating accessors of its
// own, and a category method with the same name would replace them for EventKit too.
@property (nonatomic, strong, setter=cv_setDueDate:                         ) NSDate *cv_dueDate;
@property (nonatomic, assign, getter=cv_isAllDay, setter=cv_setAllDay:      ) BOOL   cv_allDay;
@property (nonatomic, assign, getter=cv_isFloating, setter=cv_setFloating:  ) BOOL   cv_floating;
- (NSDate *)firstAvailableDate;
@end

NS_ASSUME_NONNULL_END

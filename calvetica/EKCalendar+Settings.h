//
//  EKCalendar+Settings.h
//  calvetica
//
//  Created by Adam Kirk on 11/5/13.
//
//

#import <EventKit/EventKit.h>

NS_ASSUME_NONNULL_BEGIN


@interface EKCalendar (Settings)
@property (nonatomic, assign, getter=cv_isHidden, setter=cv_setHidden:) BOOL cv_hidden;
@property (nonatomic, strong                 ) UIColor *customColor;
@end

NS_ASSUME_NONNULL_END

//
//  EKRecurrenceDayOfWeek+Utilities.h
//  calvetica
//
//  Created by Quenton Jones on 5/28/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "strings.h"

NS_ASSUME_NONNULL_BEGIN



@interface EKRecurrenceDayOfWeek (Utilities)

#pragma mark - Methods

// Returns array array of weekday symbols.
+ (NSArray *)weekdaySymbols;
/// "first Monday", "Tuesday": the day (and week) in words.
- (NSString *)cv_naturalDescription;

@end

NS_ASSUME_NONNULL_END

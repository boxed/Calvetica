//
//  UIColor+Serialization.h
//  calvetica
//
//  Created by Adam Kirk on 10/18/13.
//
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN


@interface UIColor (Serialization)

- (NSData *)archivedColor;

+ (UIColor *)colorUnarchivedFromData:(NSData *)data;

/// "r,g,b,a", or nil for a color without RGB values (a pattern color).
- (nullable NSString *)stringValue;

/// nil unless the string holds four comma separated values.
+ (nullable UIColor *)colorFromString:(nullable NSString *)string;

@end

NS_ASSUME_NONNULL_END

//
//  UIColor+Serialization.m
//  calvetica
//
//  Created by Adam Kirk on 10/18/13.
//
//

#import "UIColor+Serialization.h"

@implementation UIColor (Serialization)

- (NSData *)archivedColor
{
	return [NSKeyedArchiver archivedDataWithRootObject:self];
}

+ (UIColor *)colorUnarchivedFromData:(NSData *)data
{
	return [NSKeyedUnarchiver unarchiveObjectWithData:data];
}

- (NSString *)stringValue
{
	// Not CGColorGetComponents: a gray color has two components, not four, and a
	// pattern color none. getRed:green:blue:alpha: converts gray, and fails only
	// for colors without RGB values, which have no string form.
	CGFloat r, g, b, a;
	if (![self getRed:&r green:&g blue:&b alpha:&a]) return nil;
	return [NSString stringWithFormat:@"%f,%f,%f,%f", r, g, b, a];
}

+ (UIColor *)colorFromString:(NSString *)string
{
	// settings sync between devices and versions: anything malformed gives nil
	NSArray *components = [string componentsSeparatedByString:@","];
	if (components.count < 4) return nil;
	CGFloat r = [[components objectAtIndex:0] floatValue];
	CGFloat g = [[components objectAtIndex:1] floatValue];
	CGFloat b = [[components objectAtIndex:2] floatValue];
	CGFloat a = [[components objectAtIndex:3] floatValue];
	return [UIColor colorWithRed:r green:g blue:b alpha:a];
}

@end

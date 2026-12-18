//
//  NSString+Utilities.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "NSString+Utilities.h"


@implementation NSString (NSString_Utilities)

+ (NSString *)stringWithUUID {
	CFUUIDRef uuid = CFUUIDCreate(NULL);
	CFStringRef uuidString = CFUUIDCreateString(NULL, uuid);
	NSString *s = [NSString stringWithString:(__bridge NSString *)uuidString];
	CFRelease(uuidString);
	CFRelease(uuid);
	
	return s;
}

- (NSInteger)linesOfWordWrapTextWithFont:(UIFont *)font constraintWidth:(CGFloat)width 
{
    CGSize size = [self cv_sizeWithFont:font];
    return ceil(size.width / width);
}

- (CGFloat)totalHeightOfWordWrapTextWithFont:(UIFont *)font constraintWidth:(CGFloat)width 
{
    CGSize size = [self cv_sizeWithFont:font];
    NSInteger lines = ceil(size.width / width);
    
    return (size.height * lines);
}

- (CGSize)cv_sizeWithFont:(UIFont *)font
{
    CGSize size = [self sizeWithAttributes:@{ NSFontAttributeName : font }];
    return CGSizeMake(ceil(size.width), ceil(size.height));
}

- (void)cv_drawInRect:(CGRect)rect font:(UIFont *)font color:(UIColor *)color lineBreakMode:(NSLineBreakMode)lineBreakMode
{
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.lineBreakMode = lineBreakMode;
    // The old call always drew the first line whole, however short the rect;
    // this one clips to the rect, and callers pass rects as tall as a month dot.
    rect.size.height = MAX(rect.size.height, ceil(font.lineHeight));
    [self drawInRect:rect withAttributes:@{ NSFontAttributeName            : font,
                                            NSForegroundColorAttributeName : color,
                                            NSParagraphStyleAttributeName  : style }];
}

@end

//
//  NSString+Utilities.h
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//


NS_ASSUME_NONNULL_BEGIN

@interface NSString (NSString_Utilities)

+ (NSString *)stringWithUUID;
- (NSInteger)linesOfWordWrapTextWithFont:(UIFont *)font constraintWidth:(CGFloat)width;
- (CGFloat)totalHeightOfWordWrapTextWithFont:(UIFont *)font constraintWidth:(CGFloat)width;

/// One line's size in `font`, rounded up to whole points like the old -sizeWithFont:.
- (CGSize)cv_sizeWithFont:(UIFont *)font;
/// Draws into the current context like the old -drawInRect:withFont:lineBreakMode:,
/// but in an explicit color (the old call used the context's fill color).
/// Like the old call, it always has room for at least one whole line.
- (void)cv_drawInRect:(CGRect)rect font:(UIFont *)font color:(UIColor *)color lineBreakMode:(NSLineBreakMode)lineBreakMode;

@end

NS_ASSUME_NONNULL_END
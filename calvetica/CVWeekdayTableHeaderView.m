//
//  CVWeekdayTableHeaderView.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVWeekdayTableHeaderView.h"
#import "colors.h"
#import "geometry.h"

#define NUM_LABELS 25
#define TAG_OFFSET 99


@interface CVWeekdayTableHeaderView ()
@property (nonatomic, weak) IBOutlet UIView *redBar;
@end



@implementation CVWeekdayTableHeaderView


- (void)setDate:(NSDate *)newDate 
{
    _date = newDate;
    self.weekNumberLabel.text = [NSString stringWithFormat:@"%lu",(unsigned long)[newDate mt_weekOfYear]];
}

- (void)didMoveToWindow
{
	// Row 0 is the all-day row; the 24 hour rows below it follow the week views'
	// shared time axis, which squeezes the hours before the working day starts.
	CGFloat rowHeight	= (self.bounds.size.height - _redBar.frame.size.height) / (float)NUM_LABELS;
	CGFloat hoursTop	= _redBar.frame.size.height + rowHeight;
	CGFloat hoursHeight	= rowHeight * (NUM_LABELS - 1);
	NSInteger nightHours = PREFS.dayStartHour;

	for (NSInteger i = 0; i <= NUM_LABELS; i++) {
		UILabel *hourLabel = (UILabel *)[self viewWithTag:i + TAG_OFFSET];
		if (!hourLabel) continue;
		if (PREFS.twentyFourHourFormat && i > 0) {
			hourLabel.text = [NSString stringWithFormat:@"%ld", (long)(i - 1)];
		}
		else if (i > 0) {
			// "9am", like the times everywhere else, with the suffix set small so it
			// fits the narrow gutter (the XIB's "9a" style was unique to this view)
			NSInteger hour		= i - 1;
			UIFont *font		= hourLabel.font;
			NSString *number	= [NSString stringWithFormat:@"%ld", (long)(hour % 12 == 0 ? 12 : hour % 12)];
			NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:number
																				 attributes:@{ NSFontAttributeName : font }];
			[text appendAttributedString:[[NSAttributedString alloc] initWithString:(hour < 12 ? @"am" : @"pm")
																		 attributes:@{ NSFontAttributeName : [font fontWithSize:font.pointSize * 0.72f] }]];
			hourLabel.attributedText			= text;
			hourLabel.adjustsFontSizeToFitWidth	= YES;
			hourLabel.minimumScaleFactor		= 0.8f;
		}
		CGRect f		= hourLabel.frame;
		f.size.height	= rowHeight;
		f.size.width	= self.bounds.size.width - 5;
		f.origin.x		= 0;
		f.origin.y		= _redBar.frame.size.height;
		if (i > 0) {
			NSInteger hour	= i - 1;
			f.origin.y		= hoursTop + CVWeekAxisFractionForSeconds(hour * MTDateConstantSecondsInHour, nightHours) * hoursHeight;
			hourLabel.hidden = CVWeekAxisHourIsUnmarked(hour, nightHours);
		}
		hourLabel.frame = f;
	}
}

- (void)drawRect:(CGRect)rect 
{
    CGContextRef context = UIGraphicsGetCurrentContext();
	CGContextSetLineWidth(context, 0.5f);
    
    // add the heights of the mont hand year label to get
    CGFloat offset = _weekNumberLabel.frame.size.height;
    CGFloat h = self.bounds.size.height;
    CGFloat viewHeight = h - offset;
    
    // DRAW BACKGROUND LINES
	
    // border line
    
    NSInteger numLines = 25;
    CGFloat distanceBetweenLines = viewHeight / numLines;
    CGFloat hoursHeight = distanceBetweenLines * (numLines - 1);
    NSInteger nightHours = PREFS.dayStartHour;

    // one line above each marked hour row (the first is the all-day row's bottom edge)
	for (int i = 1; i < numLines; i++) {
        NSInteger hour = i - 1;
        if (CVWeekAxisHourIsUnmarked(hour, nightHours)) continue;
        CGFloat y = offset + floorf(distanceBetweenLines + CVWeekAxisFractionForSeconds(hour * MTDateConstantSecondsInHour, nightHours) * hoursHeight) + 0.5f;
        CGContextSetStrokeColorWithColor(context, [calTextColor() CGColor]);
		CGContextMoveToPoint(context, 0, y);
		CGContextAddLineToPoint(context, viewHeight, y);
        CGContextStrokePath(context);
	}
}




@end

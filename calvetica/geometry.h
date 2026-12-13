//
//  geometry.h
//  calvetica
//
//  Created by Adam Kirk on 6/1/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "math.h"

#define CVMAX(A, B) (((NSInteger)(A) > (NSInteger)(B)) ? A : B)
#define CVMIN(A, B) (((NSInteger)(A) < (NSInteger)(B)) ? A : B)

#define CVABS(A) (((A) < 0) ? -(A) : (A))

#define RADIANS(degrees) ((degrees * M_PI) / 180.0)

CGFloat CVPointDistance(CGPoint p1, CGPoint p2);
CGRect CVRectResize(CGRect rect, CGSize newSize);
CGPoint CVRectCenterPoint(CGRect rect);
CGPoint CVLineMidPoint(CGPoint p1, CGPoint p2);
void CVRectClosestTwoPoints(CGRect rect, CGPoint point, CGPoint *point1, CGPoint *point2);

void CVContextFillRoundedRect(CGContextRef context, CGRect rect, CGFloat radius);
void CVContextStrokeRoundedRect(CGContextRef context, CGRect rect, CGFloat radius);

#pragma mark - Week view time axis

// The week views give the hours before the working day starts less room, so the
// waking hours aren't squeezed by a third of a day that is nearly always empty.
// A night hour is this fraction of a normal hour tall, and only every
// CV_WEEK_AXIS_NIGHT_HOUR_STRIDE-th one gets a label and a grid line.
#define CV_WEEK_AXIS_NIGHT_HOUR_WEIGHT 0.4
#define CV_WEEK_AXIS_NIGHT_HOUR_STRIDE 3

/// Position (0...1) along the time axis of a time of day, given how many hours at
/// the start of the day count as night.
CGFloat CVWeekAxisFractionForSeconds(double secondsIntoDay, long nightHours);
/// The inverse: the time of day (in seconds) at a position (0...1) along the axis.
double CVWeekAxisSecondsForFraction(CGFloat fraction, long nightHours);
/// Whether an hour row is left without its own label and grid line.
bool CVWeekAxisHourIsUnmarked(long hour, long nightHours);

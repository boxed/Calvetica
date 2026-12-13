//
//  CVSearchEventCell.m
//  calvetica
//
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVSearchEventCell.h"
#import "colors.h"


@implementation CVSearchEventCell


- (void)awakeFromNib
{
	[super awakeFromNib];
    // Red subtitle was hardcoded in the XIB; follow the theme color.
    self.redSubtitleLabel.textColor = calThemeColor();
}




#pragma mark - Methods

- (void)setEvent:(EKEvent *)newEvent searchText:(NSString *)searchText 
{
    self.event = newEvent;
	
    _tinyIcon.hidden = YES;

    // update color
    self.coloredDotView.color = [_event.calendar customColor];

    // update red label
    self.redSubtitleLabel.text = (_event.isAllDay ?
                                  [_event.startingDate stringWithWeekdayMonthDayYearMonthAbbreviated:YES] :
                                  [_event.startingDate stringWithWeekdayMonthDayYearHourMinute]);

    // without a search there is no match to excerpt: just show the title
    if (searchText.length == 0) {
        self.foundTextLabel.attributedText = nil;
        self.foundTextLabel.text = _event.title;
        return;
    }

    // find which element matched and put it in the title with highlighted text
    NSString *text = nil;
    NSRange titleRange = [_event.title rangeOfString:searchText options:(NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch)];
    NSRange notesRange = [_event.notes rangeOfString:searchText options:(NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch)];
    NSRange locationRange = [_event.location rangeOfString:searchText options:(NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch)];
    BOOL startsAtBeginning = NO;
    BOOL endsAtEnding = NO;
    
    if (titleRange.location != NSNotFound && titleRange.length > 0) {
        NSString *string = _event.title;
        NSRange r = titleRange;
        
        NSInteger location = CVMAX(0, (r.location - 10));
        startsAtBeginning = location == 0;
        NSInteger length = CVMIN((string.length - location), (r.length + 20));
        endsAtEnding = length != (r.length + 20);
        text = [string substringWithRange:NSMakeRange(location, length)];

        _tinyIcon.image = nil;
        _tinyIcon.hidden = NO;
    }
    else if (notesRange.location != NSNotFound && notesRange.length > 0) {
        NSString *string = _event.notes;
        NSRange r = notesRange;
        
        NSInteger location = CVMAX(0, (r.location - 10));
        startsAtBeginning = location == 0;
        NSInteger length = CVMIN((string.length - location), (r.length + 20));
        endsAtEnding = length != (r.length + 20);
        text = [string substringWithRange:NSMakeRange(location, length)];
        
        _tinyIcon.image = [UIImage imageNamed:@"tinyicon_note"];
        _tinyIcon.hidden = NO;
    }
    else if (locationRange.location != NSNotFound && locationRange.length > 0) {
        NSString *string = _event.location;
        NSRange r = locationRange;
        
        NSInteger location = CVMAX(0, (r.location - 10));
        startsAtBeginning = location == 0;
        NSInteger length = CVMIN((string.length - location), (r.length + 20));
        endsAtEnding = length != (r.length + 20);
        text = [string substringWithRange:NSMakeRange(location, length)];

        _tinyIcon.image = [UIImage imageNamed:@"tinyicon_location"];
        _tinyIcon.hidden = NO;
    }

    NSString *excerpt = [NSString stringWithFormat:@"%@%@%@", (startsAtBeginning ? @"" : @"..."), text, (endsAtEnding ? @"" : @"...")];
    // match the way the search itself does, or "stand" won't highlight in "Standup"
    NSRange range = [excerpt rangeOfString:searchText options:(NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch)];
    NSMutableAttributedString *attributedString = [[NSMutableAttributedString alloc] initWithString:excerpt];
    if (range.location != NSNotFound) {
        [attributedString setAttributes:@{ NSForegroundColorAttributeName : patentedRed } range:range];
    }
    self.foundTextLabel.attributedText = attributedString;
}




#pragma mark - Actions

- (IBAction)cellWasTapped:(id)sender 
{
    [super cellWasTapped:sender];
    [_delegate searchCellWasTapped:self];
}

- (IBAction)cellWasSwiped:(id)sender 
{
}

@end

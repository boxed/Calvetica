//
//  CVTextToggleButton.m
//  calvetica
//
//  Created by Adam Kirk on 5/2/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVTextToggleButton.h"
#import "UILabel+Utilities.h"
#import "colors.h"


@interface CVTextToggleButton ()
@property (nonatomic, strong) UIView *selectionIndicator;
@end

@implementation CVTextToggleButton

- (void)setup 
{
    [super setup];
    self.selectable = YES;
    self.backgroundColorHighlighted = patentedClear;
    self.backgroundColorNormal = patentedClear;
    self.backgroundColorSelected = patentedClear;
}

- (void)setSelected:(BOOL)s 
{
    super.selected = s;
    if (self.selected) {
        [self.titleLabel setBlackWithLightShadow];
    } else {
        [self.titleLabel setWhiteWithDarkShadow];
    }
    [self updateSelectionIndicator];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    [self updateSelectionIndicator];
}

// A text color change alone is easy to miss, so the selected tab is also
// underlined and set in a heavier weight.
- (void)updateSelectionIndicator
{
    UILabel *label = self.titleLabel;
    if (!label) return;

    if (!self.selectionIndicator) {
        self.selectionIndicator = [[UIView alloc] init];
        self.selectionIndicator.userInteractionEnabled = NO;
        // below the label: the label has to stay the last subview (see -titleLabel)
        [self insertSubview:self.selectionIndicator atIndex:0];
    }

    // Only when it changes: this runs in layoutSubviews, and a font change invalidates
    // the label's size, which can ask for another layout pass.
    UIFont *font = [UIFont systemFontOfSize:label.font.pointSize
                                     weight:(self.selected ? UIFontWeightSemibold : UIFontWeightRegular)];
    if (![label.font isEqual:font]) {
        label.font = font;
    }

    CGFloat thickness   = 3;
    CGFloat width       = [label sizeThatFits:CGSizeMake(CGFLOAT_MAX, self.bounds.size.height)].width;
    self.selectionIndicator.frame = CGRectMake(round((self.bounds.size.width - width) / 2.0),
                                               self.bounds.size.height - thickness,
                                               width,
                                               thickness);
    self.selectionIndicator.backgroundColor = label.textColor;
    self.selectionIndicator.hidden = !self.selected;
}

@end

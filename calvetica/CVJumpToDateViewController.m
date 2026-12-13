//
//  CVJumpToDateViewController.m
//  calvetica
//
//  Created by Adam Kirk on 4/25/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVJumpToDateViewController.h"


@interface CVJumpToDateViewController ()
@property (nonatomic, weak) IBOutlet UIControl *todayButton;
@property (nonatomic, weak) IBOutlet UIControl *doneButton;
@end


@implementation CVJumpToDateViewController


- (instancetype)initWithContentViewController:(CVViewController<CVEventDayViewControllerProtocol> *)viewController
{
    self = [super init];
    if (self) {
        self.contentViewController = viewController;
        self.modalMaximizesWidth = YES;
        // header (35) + red action bar (35) + the calendar content itself
        self.modalPreferredHeight = 35 + 35 + [CVEventDayViewController preferredContentHeight];
    }
    return self;
}

- (void)viewDidLoad
{
    _contentViewController.view.frame = self.contentControllerContainer.bounds;
    _contentViewController.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.contentControllerContainer addSubview:_contentViewController.view];
    [super viewDidLoad];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    // Done confirms the picked date; Today is the shortcut beside it.
    [self layoutActionBarWithSecondaryButton:self.todayButton primaryButtons:@[self.doneButton]];
}



#pragma mark - Actions

- (IBAction)closeButtonTapped:(id)sender 
{
    NSDate *newDate = self.contentViewController.date;
    //[self.contentViewController setDate:newDate];
    self.chosenDate = newDate;
    [self.delegate jumpToDateViewController:self didFinishWithResult:CVJumpToDateResultCancelled];
}

- (IBAction)todayButtonTapped:(id)sender 
{
    NSDate *newDate = [[NSDate date] mt_startOfCurrentDay];
    self.chosenDate = newDate;
    [self.delegate jumpToDateViewController:self didFinishWithResult:CVJumpToDateResultDateChosen];
}

- (IBAction)doneButtonTapped:(id)sender 
{
    NSDate *newDate = self.contentViewController.date;
    //[self.contentViewController setDate:newDate];
    self.chosenDate = newDate;
    [self.delegate jumpToDateViewController:self didFinishWithResult:CVJumpToDateResultDateChosen];
}




#pragma mark - Modal Backdrop

- (void)modalBackdropWasTouched
{
    [self.delegate jumpToDateViewController:self didFinishWithResult:CVJumpToDateResultCancelled];
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations
{
    return UIInterfaceOrientationMaskPortrait;
}

@end

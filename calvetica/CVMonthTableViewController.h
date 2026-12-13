//
//  CVMonthTableViewController_iPad.h
//  calvetica
//
//  Created by Adam Kirk on 5/28/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "CVTodayBoxView.h"
#import "CVWeekTableViewCell.h"

NS_ASSUME_NONNULL_BEGIN



@protocol CVMonthTableViewControllerDelegate;


@interface CVMonthTableViewController : UITableViewController {
    BOOL _hasAppeared;
}

@property (nonatomic, nullable, weak  )          id<CVMonthTableViewControllerDelegate> delegate;
@property (nonatomic, strong)          NSDate                                 *startDate;
@property (nonatomic, strong)          NSDate                                 *selectedDate;
/// Keep the selected day's month unshaded (see CVWeekTableViewCell).
@property (nonatomic, assign)          BOOL                                   highlightsSelectedMonth;
@property (nonatomic, strong)          NSMutableArray                         *loadedCells;
@property (nonatomic, nullable, weak  ) IBOutlet CVTodayBoxView                         *selectedDayView;

- (void)reloadTableView;
- (void)redrawVisibleCells;
- (void)resetStartDate;
- (void)reloadRowForDate:(NSDate *)date;
- (void)scrollToRowForDate:(NSDate *)date animated:(BOOL)animated scrollPosition:(UITableViewScrollPosition)position;
- (void)scrollToRow:(NSInteger)row animated:(BOOL)animated;
- (void)scrollToSelectedDay;
- (NSInteger)rowInMiddleOfVisibleRegion;
- (void)reframeRedSelectedDaySquareAnimated:(BOOL)animated;
- (void)ensureSelectedDayVisible;
- (void)updateRowHeight;

@end



@protocol CVMonthTableViewControllerDelegate <NSObject>
- (void)monthTableViewController:(CVMonthTableViewController *)controller
                      tappedCell:(CVWeekTableViewCell *)cell
                          onDate:(NSDate *)date;
- (void)monthTableViewController:(CVMonthTableViewController *)controller
               longPressedOnCell:(CVWeekTableViewCell *)cell
                          onDate:(NSDate *)date
                 placeholderView:(UIView *)placeholder;
@end

NS_ASSUME_NONNULL_END

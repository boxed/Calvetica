//
//  CVRootTableViewController_Private.h
//  calvetica
//
//  Created by Adam Kirk on 10/17/13.
//
//

#import "CVRootTableViewController.h"

NS_ASSUME_NONNULL_BEGIN

@class CVCalendarItemCellModel;

/// Tag for a view a controller floats over the shared table view. The next
/// controller to take the table over removes whatever carries it.
static NSInteger const CVRootTableViewOverlayTag = 0xA11DA7;

@interface CVRootTableViewController ()
@property (nonatomic, strong) NSMutableArray<CVCalendarItemCellModel *> *cellModelArray;
@end

NS_ASSUME_NONNULL_END

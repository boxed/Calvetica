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

/// The model at `index`, or nil past the end. The table can ask about a row from
/// counts it took before the list was replaced (a reload is still on its way), and
/// indexing the list directly would then throw.
- (nullable id)cellModelAtIndex:(NSInteger)index;
/// A blank cell, for a row without a model: returning nil from
/// tableView:cellForRowAtIndexPath: is fatal.
- (UITableViewCell *)placeholderCellForTableView:(UITableView *)tableView;
@end

NS_ASSUME_NONNULL_END

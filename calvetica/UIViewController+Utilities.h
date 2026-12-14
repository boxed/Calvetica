//
//  UIViewController+Utilities.h
//  calvetica
//
//  Created by Adam Kirk on 6/2/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// The interface orientation of the scene showing `view`, or of the app's foreground
/// scene when the view isn't in a window yet. Stands in for UIViewController's
/// interfaceOrientation, deprecated since iOS 8.
UIInterfaceOrientation CVInterfaceOrientationForView(UIView * _Nullable view);

/// Portrait or upside down; an unknown orientation counts as portrait.
BOOL CVInterfaceOrientationIsPortraitForView(UIView * _Nullable view);

NS_ASSUME_NONNULL_END

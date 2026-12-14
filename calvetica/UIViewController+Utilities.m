//
//  UIViewController+Utilities.m
//  calvetica
//
//  Created by Adam Kirk on 6/2/11.
//  Copyright 2011 Mysterious Trousers, LLC. All rights reserved.
//

#import "UIViewController+Utilities.h"


UIInterfaceOrientation CVInterfaceOrientationForView(UIView *view)
{
    UIWindowScene *scene = view.window.windowScene;
    if (!scene) {
        for (UIScene *candidate in [UIApplication sharedApplication].connectedScenes) {
            if (![candidate isKindOfClass:[UIWindowScene class]]) continue;
            scene = (UIWindowScene *)candidate;
            if (candidate.activationState == UISceneActivationStateForegroundActive) break;
        }
    }
    return scene ? scene.interfaceOrientation : UIInterfaceOrientationUnknown;
}

BOOL CVInterfaceOrientationIsPortraitForView(UIView *view)
{
    UIInterfaceOrientation orientation = CVInterfaceOrientationForView(view);
    return orientation == UIInterfaceOrientationUnknown || UIInterfaceOrientationIsPortrait(orientation);
}

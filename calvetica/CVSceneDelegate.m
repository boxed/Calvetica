//
//  CVSceneDelegate.m
//  calvetica
//

#import "CVSceneDelegate.h"
#import "CVAppDelegate.h"
#import "CVRootViewController.h"
#import "CVSharedSettings.h"

@implementation CVSceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions
{
    // The storyboard is configured in the scene manifest, so the window and root VC are set up automatically.
    if (self.window) {
        self.window.tintColor = RGB(215, 0, 0);
        self.window.overrideUserInterfaceStyle = (UIUserInterfaceStyle)PREFS.themeStyle;
    }

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(significantTimeChanged:)
                                                 name:UIApplicationSignificantTimeChangeNotification
                                               object:nil];
}

- (CVRootViewController *)rootViewController
{
    UIViewController *root = self.window.rootViewController;
    return [root isKindOfClass:[CVRootViewController class]] ? (CVRootViewController *)root : nil;
}

- (void)significantTimeChanged:(NSNotification *)notification
{
    CVRootViewController *rvc = [self rootViewController];
    if (rvc && ![rvc.todaysDate mt_isWithinSameDay:[NSDate date]]) {
        rvc.todaysDate = [NSDate date];
        rvc.selectedDate = [NSDate date];
        [rvc refreshUIAnimated:YES];
    }
}

- (void)sceneDidBecomeActive:(UIScene *)scene
{
    CVAppDelegate *appDelegate = (CVAppDelegate *)[UIApplication sharedApplication].delegate;

    CVRootViewController *rvc = [self rootViewController];
    if (rvc) {
        // check whether it's a new day, if so update the month buttons to reflect today
        if (![rvc.todaysDate mt_isWithinSameDay:[NSDate date]]) {
            rvc.todaysDate  = [NSDate date];
            rvc.selectedDate = [NSDate date];
        }
        [rvc refreshUIAnimated:YES];
    }

    [appDelegate refreshSources];
    [appDelegate scheduleRefreshTimer];
}

- (void)sceneWillResignActive:(UIScene *)scene
{
    CVAppDelegate *appDelegate = (CVAppDelegate *)[UIApplication sharedApplication].delegate;
    [appDelegate.refreshTimer invalidate];
}

- (void)sceneDidEnterBackground:(UIScene *)scene
{
    CVAppDelegate *appDelegate = (CVAppDelegate *)[UIApplication sharedApplication].delegate;
    [appDelegate setLocalNotifs];
}

- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts
{
    UIOpenURLContext *context = URLContexts.anyObject;
    if (!context) return;

    NSURL *url = context.URL;
    NSString *action = [url host];

    NSString *queryString = [url query];
    NSMutableDictionary *options = [NSMutableDictionary new];
    if ([queryString length] > 0) {
        NSArray *pairs = [queryString componentsSeparatedByString:@"&"];
        for (NSString *pair in pairs) {
            NSArray *components = [pair componentsSeparatedByString:@"="];
            if ([components count] == 2) {
                NSString *key   = components[0];
                // nil for a malformed escape such as "%zz": skip that pair
                NSString *value = [components[1] stringByRemovingPercentEncoding];
                if (value) [options setObject:value forKey:key];
            }
        }
    }

    if ([action isEqualToString:@"add"]) {
        NSString *title = options[@"title"];
        NSString *dateString = options[@"date"];
        NSDate *date = [NSDate date];
        if ([dateString length] > 0) {
            // an unparseable date falls back to now
            date = [NSDate mt_dateFromISOString:dateString] ?: date;
        }

        CVRootViewController *rootViewController = [self rootViewController];
        [rootViewController showQuickAddWithTitle:title date:date];
    }
}

@end

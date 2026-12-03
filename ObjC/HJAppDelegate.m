#import "HJAppDelegate.h"
#import "HJControllers.h"
#import "HJStore.h"
#import "HJUI.h"

@implementation HJAppDelegate

- (BOOL)application:(UIApplication *)application
didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = HJBackground();

    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
        [appearance configureWithOpaqueBackground];
        appearance.backgroundColor = HJBackground();
        appearance.titleTextAttributes = @{NSForegroundColorAttributeName: HJText()};
        [UINavigationBar appearance].standardAppearance = appearance;
        [UINavigationBar appearance].scrollEdgeAppearance = appearance;
        [UINavigationBar appearance].compactAppearance = appearance;
    }
    [UINavigationBar appearance].tintColor = HJAccent();
    [UINavigationBar appearance].barStyle = UIBarStyleBlack;

    UIViewController *root = [HJStore shared].isSignedIn
        ? (UIViewController *)[[HJHomeVC alloc] init]
        : (UIViewController *)[[HJLoginVC alloc] init];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:root];
    [self.window makeKeyAndVisible];
    return YES;
}

- (UIInterfaceOrientationMask)application:(UIApplication *)application
  supportedInterfaceOrientationsForWindow:(UIWindow *)window {
    return UIInterfaceOrientationMaskPortrait;
}

@end
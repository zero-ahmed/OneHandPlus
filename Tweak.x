#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import "OHOOverlayWindow.h"
#import "OHOActionExecutor.h"

static NSString *const kOHOPrefsSuite = @"com.zeroahmed.onehandplus";
static NSString *const kOHOReloadNotification = @"com.zeroahmed.onehandplus/reloadPrefs";

static OHOConfig *loadOHOConfig(void) {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
    [prefs registerDefaults:@{
        @"enabled": @YES,
        @"rightHandleEnabled": @YES,
        @"handlePosition": @0.62,
        @"handleHeight": @160.0,
        @"handleWidth": @30.0,
        @"handleAlpha": @0.38,
        @"accentStyle": @0,
        @"customAccentHex": @"#0B57D0",
        @"hideOnKeyboard": @YES,
        @"amoledMode": @NO,
        @"easyMode": @NO,
        @"doubleTapLockEnabled": @YES,
        @"hapticsEnabled": @YES,
        @"lockedColorStyle": @0,
        @"hapticStrength": @1,
        @"shortThreshold": @34.0,
        @"longThreshold": @155.0,

        @"rightShortStraight": @(OHOActionPreviousApp),
        @"rightShortUp": @(OHOActionNotificationCenter),
        @"rightShortDown": @(OHOActionReachability),
        @"rightLongStraight": @(OHOActionAppSwitcher),
        @"rightLongUp": @(OHOActionControlCenter),
        @"rightLongDown": @(OHOActionQuickTools),

        @"rightShortStraightApp": @"com.apple.Preferences",
        @"rightShortUpApp": @"com.apple.mobilesafari",
        @"rightShortDownApp": @"com.apple.MobileSMS",
        @"rightLongStraightApp": @"com.apple.camera",
        @"rightLongUpApp": @"com.apple.Music",
        @"rightLongDownApp": @"com.apple.mobilenotes",

        @"quickTool0": @(OHOActionLockScreen),
        @"quickTool1": @(OHOActionScreenshot),
        @"quickTool2": @(OHOActionFlashlight),
        @"quickTool3": @(OHOActionRotationLock),
        @"quickTool4": @(OHOActionVolumeDown),
        @"quickTool5": @(OHOActionVolumeUp),
        @"quickTool6": @(OHOActionPlayPause),
        @"quickTool7": @(OHOActionPreviousApp),

        @"customAppBundleID": @"com.apple.Preferences"
    }];

    OHOConfig *cfg = [[OHOConfig alloc] init];
    cfg.enabled = [prefs boolForKey:@"enabled"];
    cfg.rightHandleEnabled = [prefs boolForKey:@"rightHandleEnabled"];
    cfg.handlePosition = [prefs doubleForKey:@"handlePosition"];
    cfg.handleHeight = [prefs doubleForKey:@"handleHeight"];
    cfg.handleWidth = [prefs doubleForKey:@"handleWidth"];
    cfg.handleAlpha = [prefs doubleForKey:@"handleAlpha"];
    cfg.accentStyle = [prefs integerForKey:@"accentStyle"];
    cfg.customAccentHex = [prefs stringForKey:@"customAccentHex"] ?: @"#0B57D0";
    cfg.hideOnKeyboard = [prefs boolForKey:@"hideOnKeyboard"];
    cfg.amoledMode = [prefs boolForKey:@"amoledMode"];
    cfg.easyMode = [prefs boolForKey:@"easyMode"];
    cfg.doubleTapLockEnabled = [prefs boolForKey:@"doubleTapLockEnabled"];
    cfg.hapticsEnabled = [prefs boolForKey:@"hapticsEnabled"];
    cfg.lockedColorStyle = [prefs integerForKey:@"lockedColorStyle"];
    cfg.hapticStrength = [prefs integerForKey:@"hapticStrength"];
    cfg.shortThreshold = [prefs doubleForKey:@"shortThreshold"];
    cfg.longThreshold = [prefs doubleForKey:@"longThreshold"];

    cfg.rightShortStraight = (OHOActionType)[prefs integerForKey:@"rightShortStraight"];
    cfg.rightShortUp = (OHOActionType)[prefs integerForKey:@"rightShortUp"];
    cfg.rightShortDown = (OHOActionType)[prefs integerForKey:@"rightShortDown"];
    cfg.rightLongStraight = (OHOActionType)[prefs integerForKey:@"rightLongStraight"];
    cfg.rightLongUp = (OHOActionType)[prefs integerForKey:@"rightLongUp"];
    cfg.rightLongDown = (OHOActionType)[prefs integerForKey:@"rightLongDown"];

    cfg.rightShortStraightApp = [prefs stringForKey:@"rightShortStraightApp"] ?: @"com.apple.Preferences";
    cfg.rightShortUpApp = [prefs stringForKey:@"rightShortUpApp"] ?: @"com.apple.mobilesafari";
    cfg.rightShortDownApp = [prefs stringForKey:@"rightShortDownApp"] ?: @"com.apple.MobileSMS";
    cfg.rightLongStraightApp = [prefs stringForKey:@"rightLongStraightApp"] ?: @"com.apple.camera";
    cfg.rightLongUpApp = [prefs stringForKey:@"rightLongUpApp"] ?: @"com.apple.Music";
    cfg.rightLongDownApp = [prefs stringForKey:@"rightLongDownApp"] ?: @"com.apple.mobilenotes";

    NSMutableArray *qt = [NSMutableArray array];
    for (int i = 0; i < 8; i++) {
        NSString *qk = [NSString stringWithFormat:@"quickTool%d", i];
        [qt addObject:@([prefs integerForKey:qk])];
    }
    cfg.quickToolsActions = qt;

    cfg.customAppBundleID = [prefs stringForKey:@"customAppBundleID"] ?: @"com.apple.Preferences";
    return cfg;
}

static void reloadConfigCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[OHOOverlayWindow sharedWindow] applyConfig:loadOHOConfig()];
    });
}

static void keyboardChangedCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    BOOL shown = [(__bridge NSString *)name isEqualToString:@"com.zeroahmed.onehandplus/kbdShow"];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[OHOOverlayWindow sharedWindow] setKeyboardVisible:shown];
    });
}

// ============================================================================
// SpringBoard Hooks
// ============================================================================
@interface SBApplication : NSObject
@property (nonatomic, readonly) NSString *bundleIdentifier;
@end

%group SpringBoardGroup

%hook SpringBoard

- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[OHOOverlayWindow sharedWindow] applyConfig:loadOHOConfig()];
    });
}

- (void)frontDisplayDidChange:(id)newDisplay {
    %orig;
    if ([newDisplay respondsToSelector:@selector(bundleIdentifier)]) {
        NSString *bid = [(SBApplication *)newDisplay bundleIdentifier];
        [[OHOActionExecutor sharedExecutor] recordFrontAppBundleID:bid];
    } else {
        [OHOActionExecutor sharedExecutor].currentFrontBundleID = nil;
    }
}

%end

%end

// ============================================================================
// UIKit App Hooks (Smart Back + Keyboard State)
// ============================================================================
%group AppGroup

%hook UIApplication

- (void)_sendWillEnterForeground:(id)arg {
    %orig;
}

%end

%end

%ctor {
    NSString *bid = [NSBundle mainBundle].bundleIdentifier;
    if ([bid isEqualToString:@"com.apple.springboard"]) {
        %init(SpringBoardGroup);
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            reloadConfigCallback,
            (__bridge CFStringRef)kOHOReloadNotification,
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            keyboardChangedCallback,
            CFSTR("com.zeroahmed.onehandplus/kbdShow"),
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            keyboardChangedCallback,
            CFSTR("com.zeroahmed.onehandplus/kbdHide"),
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
    } else if (bid.length) {
        %init(AppGroup);
        [[NSNotificationCenter defaultCenter] addObserverForName:UIKeyboardWillShowNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification *note) {
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                                 CFSTR("com.zeroahmed.onehandplus/kbdShow"),
                                                 NULL, NULL, YES);
        }];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIKeyboardWillHideNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification *note) {
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                                 CFSTR("com.zeroahmed.onehandplus/kbdHide"),
                                                 NULL, NULL, YES);
        }];
    }
}

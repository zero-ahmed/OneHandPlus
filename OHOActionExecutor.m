#import "OHOActionExecutor.h"
#import <AVFoundation/AVFoundation.h>
#import <dlfcn.h>
#import <objc/runtime.h>

@interface SBUIController : NSObject
+ (instancetype)sharedInstance;
- (BOOL)clickedMenuButton;
- (BOOL)handleHomeButtonSinglePressUp;
- (BOOL)handleHomeButtonSinglePressUp:(id)arg;
- (BOOL)handleHomeButtonDoublePressDown;
@end

@interface SBHomeHardwareButton : NSObject
- (void)singlePressUp:(id)arg;
@end

@interface UIApplication (OHOHomeButton)
- (SBHomeHardwareButton *)homeHardwareButton;
- (void)_simulateHomeButtonPress;
@end

@interface SBMainSwitcherControllerCoordinator : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isAnySwitcherVisible;
- (void)toggleMainSwitcherWithSource:(long long)source animated:(BOOL)animated;
- (void)_toggleMainSwitcherWithSource:(long long)source animated:(BOOL)animated;
@end

@interface SBMainSwitcherViewController : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isMainSwitcherVisible;
- (void)toggleSwitcherNoninteractivelyWithSource:(long long)source;
- (void)activateSwitcherNoninteractively;
- (void)dismissSwitcherNoninteractively;
@end

@interface SBCoverSheetPresentationManager : NSObject
+ (instancetype)sharedInstance;
- (void)setCoverSheetPresented:(BOOL)presented animated:(BOOL)animated withCompletion:(id)completion;
@end

@interface SBControlCenterController : NSObject
+ (instancetype)sharedInstance;
- (void)presentAnimated:(BOOL)animated;
@end

@interface SBReachabilityManager : NSObject
+ (instancetype)sharedInstance;
- (void)toggleReachability;
@end

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (void)lockUIFromSource:(int)source withOptions:(id)options;
@end

@interface SBOrientationLockManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUserLocked;
- (void)lock;
- (void)unlock;
@end

@interface UIApplication (OHOPrivate)
- (void)takeScreenshot;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end

@interface AVSystemController : NSObject
+ (instancetype)sharedAVSystemController;
- (BOOL)getVolume:(float *)volume forCategory:(NSString *)category;
- (BOOL)setVolumeTo:(float)volume forCategory:(NSString *)category;
@end

@implementation OHOActionExecutor

+ (instancetype)sharedExecutor {
    static OHOActionExecutor *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

+ (NSString *)symbolNameForAction:(OHOActionType)action {
    switch (action) {
        case OHOActionHome: return @"house.fill";
        case OHOActionAppSwitcher: return @"square.stack.3d.up.fill";
        case OHOActionPreviousApp: return @"arrow.uturn.backward";
        case OHOActionNotificationCenter: return @"bell.fill";
        case OHOActionControlCenter: return @"slider.horizontal.3";
        case OHOActionReachability: return @"arrow.down.to.line";
        case OHOActionQuickTools: return @"wrench.and.screwdriver.fill";
        case OHOActionScreenshot: return @"camera.viewfinder";
        case OHOActionLockScreen: return @"lock.fill";
        case OHOActionFlashlight: return @"flashlight.on.fill";
        case OHOActionRotationLock: return @"lock.rotation";
        case OHOActionPlayPause: return @"playpause.fill";
        case OHOActionVolumeUp: return @"speaker.wave.3.fill";
        case OHOActionVolumeDown: return @"speaker.wave.1.fill";
        case OHOActionCustomApp: return @"app.badge.fill";
        case OHOActionNone:
        default:
            return @"xmark";
    }
}

+ (NSString *)titleForAction:(OHOActionType)action {
    switch (action) {
        case OHOActionHome: return @"Home Button";
        case OHOActionAppSwitcher: return @"Recents";
        case OHOActionPreviousApp: return @"Last App";
        case OHOActionNotificationCenter: return @"Notifications";
        case OHOActionControlCenter: return @"Control Center";
        case OHOActionReachability: return @"Reachability";
        case OHOActionQuickTools: return @"Quick Tools";
        case OHOActionScreenshot: return @"Screenshot";
        case OHOActionLockScreen: return @"Lock";
        case OHOActionFlashlight: return @"Flashlight";
        case OHOActionRotationLock: return @"Rotation";
        case OHOActionPlayPause: return @"Play/Pause";
        case OHOActionVolumeUp: return @"Vol +";
        case OHOActionVolumeDown: return @"Vol -";
        case OHOActionCustomApp: return @"Open App";
        case OHOActionNone:
        default:
            return @"None";
    }
}

- (void)recordFrontAppBundleID:(NSString *)bundleID {
    if (!bundleID.length || [bundleID isEqualToString:@"com.apple.springboard"]) return;
    if (![bundleID isEqualToString:self.currentFrontBundleID]) {
        self.previousFrontBundleID = self.currentFrontBundleID;
        self.currentFrontBundleID = bundleID;
    }
}

- (void)executeAction:(OHOActionType)action onQuickTools:(dispatch_block_t)quickToolsBlock {
    [self executeAction:action customAppBundleID:self.customAppBundleID onQuickTools:quickToolsBlock];
}

- (void)executeAction:(OHOActionType)action customAppBundleID:(NSString *)bundleID onQuickTools:(dispatch_block_t)quickToolsBlock {
    if (action == OHOActionNone) return;
    NSString *targetBundleID = bundleID.length ? bundleID : self.customAppBundleID;

    dispatch_async(dispatch_get_main_queue(), ^{
        switch (action) {
            case OHOActionHome: {
                UIApplication *app = [UIApplication sharedApplication];
                BOOL handled = NO;
                if ([app respondsToSelector:@selector(homeHardwareButton)]) {
                    id hb = [app homeHardwareButton];
                    id actions = nil;
                    @try { actions = [hb valueForKey:@"buttonActions"]; } @catch (NSException *e) {}
                    SEL s1 = NSSelectorFromString(@"performSinglePressUpActions");
                    if (actions && [actions respondsToSelector:s1]) {
                        ((void (*)(id, SEL))[actions methodForSelector:s1])(actions, s1);
                        handled = YES;
                    }
                }
                if (!handled) {
                    id uiCtrl = [objc_getClass("SBUIController") sharedInstance];
                    if ([uiCtrl respondsToSelector:@selector(clickedMenuButton)]) {
                        [uiCtrl clickedMenuButton];
                    }
                }
                break;
            }
            case OHOActionAppSwitcher: {
                id coord = [objc_getClass("SBMainSwitcherControllerCoordinator") sharedInstance];
                if ([coord respondsToSelector:@selector(toggleMainSwitcherWithSource:animated:)]) {
                    [coord toggleMainSwitcherWithSource:0 animated:YES];
                } else if ([coord respondsToSelector:@selector(_toggleMainSwitcherWithSource:animated:)]) {
                    [coord _toggleMainSwitcherWithSource:0 animated:YES];
                } else {
                    id sw = [objc_getClass("SBMainSwitcherViewController") sharedInstance];
                    if ([sw respondsToSelector:@selector(toggleSwitcherNoninteractivelyWithSource:)]) {
                        [sw toggleSwitcherNoninteractivelyWithSource:0];
                    } else if ([sw respondsToSelector:@selector(activateSwitcherNoninteractively)]) {
                        [sw activateSwitcherNoninteractively];
                    } else {
                        id uiCtrl = [objc_getClass("SBUIController") sharedInstance];
                        if ([uiCtrl respondsToSelector:@selector(handleHomeButtonDoublePressDown)]) {
                            [uiCtrl handleHomeButtonDoublePressDown];
                        }
                    }
                }
                break;
            }
            case OHOActionPreviousApp: {
                if (self.previousFrontBundleID.length) {
                    [[UIApplication sharedApplication] launchApplicationWithIdentifier:self.previousFrontBundleID suspended:NO];
                }
                break;
            }
            case OHOActionNotificationCenter: {
                id cs = [objc_getClass("SBCoverSheetPresentationManager") sharedInstance];
                if ([cs respondsToSelector:@selector(setCoverSheetPresented:animated:withCompletion:)]) {
                    [cs setCoverSheetPresented:YES animated:YES withCompletion:nil];
                }
                break;
            }
            case OHOActionControlCenter: {
                id cc = [objc_getClass("SBControlCenterController") sharedInstance];
                if ([cc respondsToSelector:@selector(presentAnimated:)]) {
                    [cc presentAnimated:YES];
                }
                break;
            }
            case OHOActionReachability: {
                id rm = [objc_getClass("SBReachabilityManager") sharedInstance];
                if ([rm respondsToSelector:@selector(toggleReachability)]) {
                    [rm toggleReachability];
                }
                break;
            }
            case OHOActionQuickTools: {
                if (quickToolsBlock) quickToolsBlock();
                break;
            }
            case OHOActionScreenshot: {
                if ([[UIApplication sharedApplication] respondsToSelector:@selector(takeScreenshot)]) {
                    [[UIApplication sharedApplication] takeScreenshot];
                }
                break;
            }
            case OHOActionLockScreen: {
                id lm = [objc_getClass("SBLockScreenManager") sharedInstance];
                if ([lm respondsToSelector:@selector(lockUIFromSource:withOptions:)]) {
                    [lm lockUIFromSource:1 withOptions:nil];
                }
                break;
            }
            case OHOActionFlashlight: {
                Class fcCls = objc_getClass("SBUIFlashlightController");
                if (fcCls && [fcCls respondsToSelector:@selector(sharedInstance)]) {
                    id fc = ((id (*)(id, SEL))[fcCls methodForSelector:@selector(sharedInstance)])(fcCls, @selector(sharedInstance));
                    SEL levelSel = NSSelectorFromString(@"level");
                    SEL onSel = NSSelectorFromString(@"turnPowerOn");
                    SEL offSel = NSSelectorFromString(@"turnPowerOff");
                    SEL setLevelSel = NSSelectorFromString(@"setLevel:");
                    if (fc && [fc respondsToSelector:levelSel]) {
                        NSUInteger lvl = ((NSUInteger (*)(id, SEL))[fc methodForSelector:levelSel])(fc, levelSel);
                        if (lvl > 0) {
                            if ([fc respondsToSelector:offSel]) {
                                ((void (*)(id, SEL))[fc methodForSelector:offSel])(fc, offSel);
                            } else if ([fc respondsToSelector:setLevelSel]) {
                                ((void (*)(id, SEL, NSUInteger))[fc methodForSelector:setLevelSel])(fc, setLevelSel, 0);
                            }
                        } else {
                            if ([fc respondsToSelector:onSel]) {
                                ((void (*)(id, SEL))[fc methodForSelector:onSel])(fc, onSel);
                            } else if ([fc respondsToSelector:setLevelSel]) {
                                ((void (*)(id, SEL, NSUInteger))[fc methodForSelector:setLevelSel])(fc, setLevelSel, 1);
                            }
                        }
                        break;
                    }
                }
                AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
                if (device && [device hasTorch]) {
                    if ([device lockForConfiguration:nil]) {
                        BOOL turnOn = (device.torchMode == AVCaptureTorchModeOff);
                        if (turnOn) {
                            [device setTorchModeOnWithLevel:1.0 error:nil];
                        } else {
                            device.torchMode = AVCaptureTorchModeOff;
                        }
                        [device unlockForConfiguration];
                    }
                }
                break;
            }
            case OHOActionRotationLock: {
                id olm = [objc_getClass("SBOrientationLockManager") sharedInstance];
                if ([olm respondsToSelector:@selector(isUserLocked)]) {
                    if ([olm isUserLocked]) {
                        [olm unlock];
                    } else {
                        [olm lock];
                    }
                }
                break;
            }
            case OHOActionPlayPause: {
                void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
                if (mr) {
                    typedef Boolean (*MRSendCmdFn)(uint32_t, CFDictionaryRef);
                    MRSendCmdFn sendCmd = (MRSendCmdFn)dlsym(mr, "MRMediaRemoteSendCommand");
                    if (sendCmd) {
                        sendCmd(2, NULL);
                    }
                }
                break;
            }
            case OHOActionVolumeUp:
            case OHOActionVolumeDown: {
                Class avSys = objc_getClass("AVSystemController");
                if ([avSys respondsToSelector:@selector(sharedAVSystemController)]) {
                    id ctrl = [avSys sharedAVSystemController];
                    float vol = 0.5f;
                    if ([ctrl getVolume:&vol forCategory:@"Audio/Video"]) {
                        float delta = (action == OHOActionVolumeUp) ? 0.0625f : -0.0625f;
                        [ctrl setVolumeTo:fmaxf(0.0f, fminf(1.0f, vol + delta)) forCategory:@"Audio/Video"];
                    }
                }
                break;
            }
            case OHOActionCustomApp: {
                if (targetBundleID.length) {
                    [[UIApplication sharedApplication] launchApplicationWithIdentifier:targetBundleID suspended:NO];
                }
                break;
            }
            case OHOActionNone:
            default:
                break;
        }
    });
}

@end

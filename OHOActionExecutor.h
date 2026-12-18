#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, OHOActionType) {
    OHOActionNone = 0,
    OHOActionHome = 1,
    OHOActionAppSwitcher = 2,
    OHOActionPreviousApp = 3,
    OHOActionNotificationCenter = 4,
    OHOActionControlCenter = 5,
    OHOActionReachability = 6,
    OHOActionQuickTools = 7,
    OHOActionScreenshot = 8,
    OHOActionLockScreen = 9,
    OHOActionFlashlight = 10,
    OHOActionRotationLock = 11,
    OHOActionPlayPause = 12,
    OHOActionVolumeUp = 13,
    OHOActionVolumeDown = 14,
    OHOActionCustomApp = 15
};

@interface OHOActionExecutor : NSObject

@property (nonatomic, copy) NSString *customAppBundleID;
@property (nonatomic, copy) NSString *currentFrontBundleID;
@property (nonatomic, copy) NSString *previousFrontBundleID;

+ (instancetype)sharedExecutor;
+ (NSString *)symbolNameForAction:(OHOActionType)action;
+ (NSString *)titleForAction:(OHOActionType)action;

- (void)executeAction:(OHOActionType)action onQuickTools:(dispatch_block_t)quickToolsBlock;
- (void)executeAction:(OHOActionType)action customAppBundleID:(NSString *)bundleID onQuickTools:(dispatch_block_t)quickToolsBlock;
- (void)recordFrontAppBundleID:(NSString *)bundleID;

@end

#import <UIKit/UIKit.h>
#import "OHOActionExecutor.h"

@interface OHOConfig : NSObject
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) BOOL rightHandleEnabled;
@property (nonatomic, assign) CGFloat handlePosition; // 0.15 .. 0.88
@property (nonatomic, assign) CGFloat handleHeight;   // 80 .. 260
@property (nonatomic, assign) CGFloat handleWidth;    // 14 .. 40
@property (nonatomic, assign) CGFloat handleAlpha;    // 0.0 .. 0.6
@property (nonatomic, assign) NSInteger accentStyle;  // 0: Pixel Blue, 1: Dark, 2: Light, 3: Teal, 4: Lavender, 5: High Contrast, 6: Custom
@property (nonatomic, copy) NSString *customAccentHex;
@property (nonatomic, assign) BOOL hideOnKeyboard;
@property (nonatomic, assign) BOOL amoledMode;
@property (nonatomic, assign) BOOL easyMode;
@property (nonatomic, assign) BOOL doubleTapLockEnabled;
@property (nonatomic, assign) BOOL hapticsEnabled;
@property (nonatomic, assign) NSInteger lockedColorStyle; // 0: Negative, 1: Red, 2: Amber, 3: Gray, 4: White
@property (nonatomic, assign) NSInteger hapticStrength; // 0: Light, 1: Medium, 2: Rigid
@property (nonatomic, assign) CGFloat shortThreshold;
@property (nonatomic, assign) CGFloat longThreshold;

// 6 Right gestures + per-gesture custom apps
@property (nonatomic, assign) OHOActionType rightShortStraight;
@property (nonatomic, assign) OHOActionType rightShortUp;
@property (nonatomic, assign) OHOActionType rightShortDown;
@property (nonatomic, assign) OHOActionType rightLongStraight;
@property (nonatomic, assign) OHOActionType rightLongUp;
@property (nonatomic, assign) OHOActionType rightLongDown;

@property (nonatomic, copy) NSString *rightShortStraightApp;
@property (nonatomic, copy) NSString *rightShortUpApp;
@property (nonatomic, copy) NSString *rightShortDownApp;
@property (nonatomic, copy) NSString *rightLongStraightApp;
@property (nonatomic, copy) NSString *rightLongUpApp;
@property (nonatomic, copy) NSString *rightLongDownApp;

@property (nonatomic, copy) NSArray<NSNumber *> *quickToolsActions;
@property (nonatomic, copy) NSString *customAppBundleID;
@end

@interface OHOOverlayWindow : UIWindow
+ (instancetype)sharedWindow;
- (void)applyConfig:(OHOConfig *)config;
- (void)setKeyboardVisible:(BOOL)visible;
@end

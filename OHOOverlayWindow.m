#import "OHOOverlayWindow.h"
#import "OHOCompat.h"

@implementation OHOConfig
@end

#import <UIKit/UIGestureRecognizerSubclass.h>

@interface OHOEdgePanGestureRecognizer : UIGestureRecognizer
@end

@implementation OHOEdgePanGestureRecognizer

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    if (self.numberOfTouches > 1) {
        self.state = UIGestureRecognizerStateFailed;
        return;
    }
    self.state = UIGestureRecognizerStateBegan;
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesMoved:touches withEvent:event];
    if (self.state == UIGestureRecognizerStateBegan || self.state == UIGestureRecognizerStateChanged) {
        self.state = UIGestureRecognizerStateChanged;
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesEnded:touches withEvent:event];
    if (self.state == UIGestureRecognizerStateBegan || self.state == UIGestureRecognizerStateChanged) {
        self.state = UIGestureRecognizerStateEnded;
    } else {
        self.state = UIGestureRecognizerStateFailed;
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesCancelled:touches withEvent:event];
    self.state = UIGestureRecognizerStateCancelled;
}

- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)preventingGestureRecognizer {
    return NO;
}

- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)preventedGestureRecognizer {
    return ![preventedGestureRecognizer isKindOfClass:[UITapGestureRecognizer class]];
}

@end

@interface OHOEdgeHandleView : UIView
@end

@implementation OHOEdgeHandleView
@end

@interface OHOOverlayWindow () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) OHOConfig *config;
@property (nonatomic, strong) OHOEdgeHandleView *rightHandleView;
@property (nonatomic, strong) UIView *rightPillView;
@property (nonatomic, strong) OHOEdgeHandleView *leftHandleView;
@property (nonatomic, strong) UIView *leftPillView;

// Teardrop Indicator
@property (nonatomic, strong) CAShapeLayer *teardropLayer;
@property (nonatomic, strong) CALayer *highContrastBackdrop;
@property (nonatomic, strong) CAShapeLayer *highContrastMask;
@property (nonatomic, strong) CALayer *iconContrastBackdrop;
@property (nonatomic, strong) CAShapeLayer *longRingLayer;
@property (nonatomic, strong) UIImageView *actionIconView;
@property (nonatomic, strong) UILabel *actionLabel;

// Idle Pill High Contrast Backdrop
@property (nonatomic, strong) CALayer *pillHighContrastBackdrop;

// Quick Tools Popup
@property (nonatomic, strong) UIView *quickToolsBackdrop;
@property (nonatomic, strong) UIVisualEffectView *quickToolsCard;

// Gesture Tracking
@property (nonatomic, assign) BOOL trackingRight;
@property (nonatomic, assign) CGPoint startPoint;
@property (nonatomic, assign) BOOL crossedShort;
@property (nonatomic, assign) BOOL crossedLong;
@property (nonatomic, assign) OHOActionType activeAction;
@property (nonatomic, copy) NSString *activeCustomAppBundleID;
@property (nonatomic, assign) BOOL keyboardHidden;
@property (nonatomic, assign) BOOL handleLocked;
@property (nonatomic, assign) BOOL repositioningMode;
@property (nonatomic, strong) NSTimer *holdTimer;
@property (nonatomic, assign) NSTimeInterval lastRepositionTapTime;
@property (nonatomic, assign) BOOL movedDuringTap;
@property (nonatomic, copy) NSString *activeFrontBundleID;

// Haptics
@property (nonatomic, strong) id shortImpact;
@property (nonatomic, strong) id longImpact;
@property (nonatomic, strong) id cancelImpact;
@end

@implementation OHOOverlayWindow

+ (instancetype)sharedWindow {
    static OHOOverlayWindow *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGRect bounds = [UIScreen mainScreen].bounds;
        shared = [[self alloc] initWithFrame:bounds];
    });
    return shared;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.windowLevel = UIWindowLevelAlert + 500.0;
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.rootViewController = [[UIViewController alloc] init];
        self.rootViewController.view.backgroundColor = [UIColor clearColor];
        self.hidden = NO;

        [self setupHandles];
        [self setupIndicatorLayers];
        [[UIDevice currentDevice] beginGeneratingDeviceOrientationNotifications];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(updateHandleVisibility)
                                                     name:UIDeviceOrientationDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (BOOL)_canAffectStatusBarAppearance {
    return NO;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.config.enabled) return nil;

    if (self.quickToolsBackdrop && !self.quickToolsBackdrop.hidden) {
        UIView *hit = [super hitTest:point withEvent:event];
        return hit ?: self.quickToolsBackdrop;
    }

    if (self.keyboardHidden) return nil;

    if (self.handleLocked) {
        if (self.config.rightHandleEnabled && !self.rightHandleView.hidden) {
            CGRect rPill = [self.rightHandleView convertRect:self.rightPillView.frame toView:self];
            if (CGRectContainsPoint(CGRectInset(rPill, -22.0, -12.0), point)) return self.rightHandleView;
        }
        return nil;
    }

    if (self.config.rightHandleEnabled && !self.rightHandleView.hidden) {
        CGRect f = self.rightHandleView.frame;
        CGFloat extraX = self.repositioningMode ? 36.0 : 14.0;
        if (point.x >= (f.origin.x - extraX) && point.y >= (f.origin.y - 12.0) && point.y <= (CGRectGetMaxY(f) + 12.0)) {
            return self.rightHandleView;
        }
    }
    return nil;
}

- (void)setupHandles {
    // Right Handle: visually unchanged floating pill, backed by a 0.001-alpha hit-testable overlay to the rightmost pixel
    _rightHandleView = [[OHOEdgeHandleView alloc] initWithFrame:CGRectZero];
    _rightHandleView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.001];
    _rightHandleView.multipleTouchEnabled = NO;
    _rightPillView = [[UIView alloc] initWithFrame:CGRectZero];
    _rightPillView.layer.cornerRadius = 2.5;
    _rightPillView.layer.masksToBounds = YES;
    _rightPillView.userInteractionEnabled = NO;
    Class backdropCls = NSClassFromString(@"CABackdropLayer");
    Class filterCls = NSClassFromString(@"CAFilter");
    if (backdropCls && filterCls) {
        _pillHighContrastBackdrop = [[backdropCls alloc] init];
        _pillHighContrastBackdrop.filters = @[[filterCls performSelector:@selector(filterWithType:) withObject:@"colorInvert"]];
        _pillHighContrastBackdrop.hidden = YES;
        [_rightPillView.layer addSublayer:_pillHighContrastBackdrop];
    }
    [_rightHandleView addSubview:_rightPillView];

    OHOEdgePanGestureRecognizer *edgePan = [[OHOEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleEdgePan:)];
    edgePan.delaysTouchesBegan = YES;
    edgePan.cancelsTouchesInView = YES;
    edgePan.delegate = self;
    [_rightHandleView addGestureRecognizer:edgePan];

    UITapGestureRecognizer *rightDblTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleDoubleTap:)];
    rightDblTap.numberOfTapsRequired = 2;
    rightDblTap.delaysTouchesBegan = NO;
    rightDblTap.cancelsTouchesInView = NO;
    [_rightHandleView addGestureRecognizer:rightDblTap];
    [self.rootViewController.view addSubview:_rightHandleView];

    // Left Handle (kept hidden)
    _leftHandleView = [[OHOEdgeHandleView alloc] initWithFrame:CGRectZero];
    _leftHandleView.backgroundColor = [UIColor clearColor];
    _leftPillView = [[UIView alloc] initWithFrame:CGRectZero];
    _leftPillView.layer.cornerRadius = 2.5;
    _leftPillView.userInteractionEnabled = NO;
    [_leftHandleView addSubview:_leftPillView];
    [self.rootViewController.view addSubview:_leftHandleView];
}

- (void)setupIndicatorLayers {
    _teardropLayer = [CAShapeLayer layer];
    _teardropLayer.hidden = YES;
    [self.rootViewController.view.layer addSublayer:_teardropLayer];

    Class backdropCls = NSClassFromString(@"CABackdropLayer");
    Class filterCls = NSClassFromString(@"CAFilter");
    if (backdropCls && filterCls) {
        _highContrastBackdrop = [[backdropCls alloc] init];
        _highContrastBackdrop.frame = self.bounds;
        _highContrastBackdrop.filters = @[[filterCls performSelector:@selector(filterWithType:) withObject:@"colorInvert"]];
        _highContrastMask = [CAShapeLayer layer];
        _highContrastBackdrop.mask = _highContrastMask;
        _highContrastBackdrop.hidden = YES;
        [self.rootViewController.view.layer addSublayer:_highContrastBackdrop];
    }

    _longRingLayer = [CAShapeLayer layer];
    _longRingLayer.fillColor = [UIColor clearColor].CGColor;
    _longRingLayer.lineWidth = 2.5;
    _longRingLayer.hidden = YES;
    [self.rootViewController.view.layer addSublayer:_longRingLayer];

    _actionIconView = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 22, 22)];
    _actionIconView.contentMode = UIViewContentModeScaleAspectFit;
    _actionIconView.hidden = YES;
    [self.rootViewController.view addSubview:_actionIconView];

    if (backdropCls && filterCls) {
        _iconContrastBackdrop = [[backdropCls alloc] init];
        _iconContrastBackdrop.frame = CGRectMake(0, 0, 22, 22);
        [self configureBackdropLayer:_iconContrastBackdrop autoBW:YES];
        _iconContrastBackdrop.hidden = YES;
        [self.rootViewController.view.layer addSublayer:_iconContrastBackdrop];
    }

    _actionLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 110, 20)];
    _actionLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    _actionLabel.textAlignment = NSTextAlignmentCenter;
    _actionLabel.layer.cornerRadius = 8.0;
    _actionLabel.layer.masksToBounds = YES;
    _actionLabel.hidden = YES;
    [self.rootViewController.view addSubview:_actionLabel];
}

- (UIColor *)colorFromHexString:(NSString *)hexStr {
    if (!hexStr.length) return [UIColor systemBlueColor];
    NSString *clean = [hexStr stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned int val = 0;
    [[NSScanner scannerWithString:clean] scanHexInt:&val];
    return [UIColor colorWithRed:((val >> 16) & 0xFF) / 255.0
                           green:((val >> 8) & 0xFF) / 255.0
                            blue:(val & 0xFF) / 255.0
                           alpha:0.95];
}

- (BOOL)isDarkAppearance {
    if (@available(iOS 12.0, *)) {
        return (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    }
    return NO;
}

- (CGRect)activeScreenBounds {
    if (@available(iOS 13.0, *)) {
        if (self.windowScene) return self.windowScene.coordinateSpace.bounds;
    }
    return [UIScreen mainScreen].bounds;
}

- (UIColor *)accentColor {
    BOOL isDark = [self isDarkAppearance];
    switch (self.config.accentStyle) {
        case 1: return [UIColor colorWithWhite:0.15 alpha:0.94];
        case 2: return [UIColor colorWithWhite:0.95 alpha:0.94];
        case 3: return isDark ? [UIColor colorWithRed:0.50 green:0.80 blue:0.77 alpha:0.95] : [UIColor colorWithRed:0.00 green:0.41 blue:0.36 alpha:0.95];
        case 4: return isDark ? [UIColor colorWithRed:0.82 green:0.74 blue:1.00 alpha:0.95] : [UIColor colorWithRed:0.40 green:0.31 blue:0.64 alpha:0.95];
        case 5: return [UIColor whiteColor]; // High Contrast (Heavier)
        case 6: return [self colorFromHexString:self.config.customAccentHex];
        case 7: return [UIColor whiteColor]; // Auto B/W (Lighter)
        case 0:
        default:
            return isDark ? [UIColor colorWithRed:0.66 green:0.78 blue:0.98 alpha:0.95] : [UIColor colorWithRed:0.04 green:0.34 blue:0.82 alpha:0.95];
    }
}

- (UIColor *)onAccentColor {
    BOOL isDark = [self isDarkAppearance];
    if (self.config.accentStyle == 5 || self.config.accentStyle == 7) {
        // Light UI -> dark/black inverted bar -> white icon; Dark UI -> light/white inverted bar -> black icon
        return isDark ? [UIColor blackColor] : [UIColor whiteColor];
    }
    if (self.config.accentStyle == 2) return [UIColor blackColor];
    if (self.config.accentStyle == 6) {
        CGFloat r = 0, g = 0, b = 0, a = 1;
        [[self accentColor] getRed:&r green:&g blue:&b alpha:&a];
        CGFloat lum = 0.299 * r + 0.587 * g + 0.114 * b;
        return (lum > 0.6) ? [UIColor blackColor] : [UIColor whiteColor];
    }
    if (self.config.accentStyle == 1) return [UIColor whiteColor];
    return isDark ? [UIColor colorWithRed:0.02 green:0.12 blue:0.29 alpha:1.0] : [UIColor whiteColor];
}

- (void)prepareHaptics {
    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackStyle shortStyle = UIImpactFeedbackStyleLight;
        UIImpactFeedbackStyle longStyle = UIImpactFeedbackStyleMedium;
        if (self.config.hapticStrength == 1) {
            shortStyle = UIImpactFeedbackStyleMedium;
            longStyle = UIImpactFeedbackStyleHeavy;
        } else if (self.config.hapticStrength == 2) {
            shortStyle = UIImpactFeedbackStyleMedium;
            if (@available(iOS 13.0, *)) {
                longStyle = UIImpactFeedbackStyleRigid;
            } else {
                longStyle = UIImpactFeedbackStyleHeavy;
            }
        }
        _shortImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:shortStyle];
        _longImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:longStyle];
        _cancelImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    } else {
        _shortImpact = nil;
        _longImpact = nil;
        _cancelImpact = nil;
    }
}

- (void)attachToActiveSceneIfNeeded {
    if (@available(iOS 13.0, *)) {
        if (self.windowScene) return;
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                self.windowScene = (UIWindowScene *)scene;
                break;
            }
        }
    }
}

- (UIColor *)lockedPillColor {
    switch (self.config.lockedColorStyle) {
        case 1: return [UIColor systemRedColor];
        case 2: return [UIColor systemOrangeColor];
        case 3: return [UIColor systemGrayColor];
        case 4: return [UIColor whiteColor];
        case 0:
        default: {
            // Negative (inverted RGB) of currently selected accent color
            CGFloat r = 0, g = 0, b = 0, a = 1;
            [[self accentColor] getRed:&r green:&g blue:&b alpha:&a];
            return [UIColor colorWithRed:(1.0 - r) green:(1.0 - g) blue:(1.0 - b) alpha:a];
        }
    }
}

- (UIColor *)currentPillColor {
    if (self.config.amoledMode || self.config.handleAlpha <= 0.01) {
        return [UIColor clearColor];
    }
    if ((self.config.accentStyle == 5 || self.config.accentStyle == 7) && !self.handleLocked) {
        return [UIColor clearColor];
    }
    UIColor *base = self.handleLocked ? [self lockedPillColor] : [self accentColor];
    return [base colorWithAlphaComponent:self.config.handleAlpha];
}

- (void)configureBackdropLayer:(CALayer *)backdrop autoBW:(BOOL)autoBW {
    Class filterCls = NSClassFromString(@"CAFilter");
    if (!backdrop || !filterCls) return;
    if (autoBW) {
        // Lighter B/W snap: low-res 0.1x backdrop + desaturate + high contrast + invert -> pure B/W
        if ([backdrop respondsToSelector:@selector(setScale:)]) {
            [backdrop setValue:@(0.1) forKey:@"scale"];
        }
        id mono = [filterCls performSelector:@selector(filterWithType:) withObject:@"colorMonochrome"];
        [mono setValue:(id)[UIColor whiteColor].CGColor forKey:@"inputColor"];
        [mono setValue:@1.0 forKey:@"inputAmount"];
        id contrast = [filterCls performSelector:@selector(filterWithType:) withObject:@"colorContrast"];
        [contrast setValue:@10.0 forKey:@"inputAmount"];
        id invert = [filterCls performSelector:@selector(filterWithType:) withObject:@"colorInvert"];
        backdrop.filters = @[mono, contrast, invert];
    } else {
        if ([backdrop respondsToSelector:@selector(setScale:)]) {
            [backdrop setValue:@(1.0) forKey:@"scale"];
        }
        id invert = [filterCls performSelector:@selector(filterWithType:) withObject:@"colorInvert"];
        backdrop.filters = @[invert];
    }
}

- (void)finishRepositioningAndSave {
    if (!self.repositioningMode) return;
    self.repositioningMode = NO;
    self.lastRepositionTapTime = 0;
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:@"com.zeroahmed.onehandplus"];
    [prefs setDouble:self.config.handlePosition forKey:@"handlePosition"];
    [prefs synchronize];
    if (self.config.hapticsEnabled) {
        OHOPrepareImpact(self.longImpact);
        OHOFireImpact(self.longImpact, 1.0);
    }
    [self updatePillAppearance];
}

- (void)handleDoubleTap:(UITapGestureRecognizer *)tap {
    if (self.repositioningMode) {
        [self finishRepositioningAndSave];
        return;
    }
    if (!self.config.doubleTapLockEnabled) return;
    self.handleLocked = !self.handleLocked;
    if (self.config.hapticsEnabled) {
        OHOPrepareImpact(self.shortImpact);
        OHOFireImpact(self.shortImpact, 0.9);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.07 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            OHOFireImpact(self.shortImpact, 0.6);
        });
    }
    [self updatePillAppearance];
}

- (void)updatePillAppearance {
    BOOL useBackdrop = ((self.config.accentStyle == 5 || self.config.accentStyle == 7) && !self.handleLocked && !self.repositioningMode && !self.config.amoledMode);
    if (self.pillHighContrastBackdrop) {
        if (useBackdrop) {
            [self configureBackdropLayer:self.pillHighContrastBackdrop autoBW:(self.config.accentStyle == 7)];
        }
        self.pillHighContrastBackdrop.hidden = !useBackdrop;
        self.pillHighContrastBackdrop.frame = self.rightPillView.bounds;
    }
    if (self.repositioningMode) {
        self.rightPillView.hidden = NO;
        self.rightPillView.backgroundColor = [UIColor systemYellowColor];
        return;
    }
    UIColor *pillCol = [self currentPillColor];
    [UIView animateWithDuration:0.18 animations:^{
        self.rightPillView.backgroundColor = pillCol;
        self.leftPillView.backgroundColor = pillCol;
    }];
}

- (BOOL)isLandscapeOrientation {
    UIDeviceOrientation devOrient = [UIDevice currentDevice].orientation;
    if (UIDeviceOrientationIsLandscape(devOrient)) return YES;
    if (UIDeviceOrientationIsPortrait(devOrient)) return NO;
    CGRect bounds = [self activeScreenBounds];
    if (@available(iOS 13.0, *)) {
        if (self.windowScene && UIInterfaceOrientationIsLandscape(self.windowScene.interfaceOrientation)) {
            return YES;
        }
    }
    return bounds.size.width > bounds.size.height;
}

- (void)updateHandleVisibility {
    if (!self.config) return;
    BOOL hiddenAll = (!self.config.enabled || self.keyboardHidden || [self isLandscapeOrientation]);
    self.rightHandleView.hidden = (hiddenAll || !self.config.rightHandleEnabled);
    self.leftHandleView.hidden = YES;
}

- (void)applyConfig:(OHOConfig *)config {
    [self attachToActiveSceneIfNeeded];
    _config = config;
    if (!config.doubleTapLockEnabled) {
        self.handleLocked = NO;
    }
    [OHOActionExecutor sharedExecutor].customAppBundleID = config.customAppBundleID;
    [self prepareHaptics];

    CGRect bounds = [self activeScreenBounds];
    self.frame = bounds;
    CGFloat h = fmax(60.0, fmin(300.0, config.handleHeight));
    CGFloat w = fmax(14.0, fmin(56.0, config.handleWidth));
    CGFloat centerY = bounds.size.height * fmax(0.15, fmin(0.88, config.handlePosition));
    CGFloat y = fmax(20.0, fmin(bounds.size.height - h - 10.0, centerY - h * 0.5));

    UIColor *pillCol = self.repositioningMode ? [UIColor systemYellowColor] : [self currentPillColor];
    BOOL useBackdrop = ((config.accentStyle == 5 || config.accentStyle == 7) && !self.handleLocked && !self.repositioningMode && !config.amoledMode);
    self.rightHandleView.frame = CGRectMake(bounds.size.width - w, y, w + 4.0, h);
    self.rightPillView.frame = CGRectMake(w - 6.0, 4.0, 5.0, h - 8.0);
    self.rightPillView.backgroundColor = pillCol;
    if (self.pillHighContrastBackdrop) {
        if (useBackdrop) {
            [self configureBackdropLayer:self.pillHighContrastBackdrop autoBW:(config.accentStyle == 7)];
        }
        self.pillHighContrastBackdrop.frame = self.rightPillView.bounds;
        self.pillHighContrastBackdrop.hidden = !useBackdrop;
    }
    if (self.highContrastBackdrop) {
        self.highContrastBackdrop.frame = bounds;
    }

    self.leftHandleView.frame = CGRectMake(-4.0, y, w + 4.0, h);
    self.leftPillView.frame = CGRectMake(5.0, 4.0, 5.0, h - 8.0);
    self.leftPillView.backgroundColor = pillCol;
    [self updateHandleVisibility];
    self.hidden = NO;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self updateHandleVisibility];
}

- (void)setKeyboardVisible:(BOOL)visible {
    self.keyboardHidden = (visible && self.config.hideOnKeyboard);
    [self updateHandleVisibility];
}

#pragma mark - Touch Handling & Teardrop Indicator

- (void)handleEdgePan:(OHOEdgePanGestureRecognizer *)pan {
    CGPoint loc = [pan locationInView:self.rootViewController.view];
    if (pan.state == UIGestureRecognizerStateBegan) {
        [self handleTouchBeganAt:loc isRight:YES];
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        [self handleTouchMovedAt:loc isRight:YES];
    } else if (pan.state == UIGestureRecognizerStateEnded) {
        [self handleTouchEndedCancelled:NO isRight:YES];
    } else if (pan.state == UIGestureRecognizerStateCancelled || pan.state == UIGestureRecognizerStateFailed) {
        [self handleTouchEndedCancelled:YES isRight:YES];
    }
}

- (NSString *)customAppForDelta:(CGPoint)delta isRight:(BOOL)isRight isLong:(BOOL)isLong {
    CGFloat inwardX = isRight ? -delta.x : delta.x;
    if (inwardX < self.config.shortThreshold || !isRight) return self.config.customAppBundleID;

    CGFloat ratio = delta.y / fmax(1.0, inwardX);
    BOOL isUp = (ratio <= -0.52);
    BOOL isDown = (ratio >= 0.52);

    NSString *bid = nil;
    if (isLong) {
        if (isUp) bid = self.config.rightLongUpApp;
        else if (isDown) bid = self.config.rightLongDownApp;
        else bid = self.config.rightLongStraightApp;
    } else {
        if (self.config.easyMode) bid = self.config.rightShortStraightApp;
        else if (isUp) bid = self.config.rightShortUpApp;
        else if (isDown) bid = self.config.rightShortDownApp;
        else bid = self.config.rightShortStraightApp;
    }
    return bid.length ? bid : self.config.customAppBundleID;
}

- (OHOActionType)actionForDelta:(CGPoint)delta isRight:(BOOL)isRight isLong:(BOOL)isLong {
    CGFloat inwardX = isRight ? -delta.x : delta.x;
    if (inwardX < self.config.shortThreshold) return OHOActionNone;

    CGFloat ratio = delta.y / fmax(1.0, inwardX);
    BOOL isUp = (ratio <= -0.52);
    BOOL isDown = (ratio >= 0.52);

    if (!isRight) return OHOActionNone;
    if (isLong) {
        if (isUp) return self.config.rightLongUp;
        if (isDown) return self.config.rightLongDown;
        return self.config.rightLongStraight;
    } else {
        if (self.config.easyMode) return self.config.rightShortStraight;
        if (isUp) return self.config.rightShortUp;
        if (isDown) return self.config.rightShortDown;
        return self.config.rightShortStraight;
    }
}

- (void)cancelHoldTimer {
    if (self.holdTimer) {
        [self.holdTimer invalidate];
        self.holdTimer = nil;
    }
}

- (void)enterRepositionMode {
    self.holdTimer = nil;
    self.repositioningMode = YES;
    [self hideTeardrop];
    if (self.config.hapticsEnabled) {
        OHOPrepareImpact(self.longImpact);
        OHOFireImpact(self.longImpact, 1.0);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            OHOFireImpact(self.longImpact, 1.0);
        });
    }
    [self updatePillAppearance];
}

- (void)handleTouchBeganAt:(CGPoint)loc isRight:(BOOL)isRight {
    self.startPoint = loc;
    self.movedDuringTap = NO;
    if (self.handleLocked || self.repositioningMode) return;
    self.trackingRight = isRight;
    self.crossedShort = NO;
    self.crossedLong = NO;
    self.activeAction = OHOActionNone;
    [self cancelHoldTimer];
    OHOPrepareImpact(self.shortImpact);
    OHOPrepareImpact(self.longImpact);
    OHOPrepareImpact(self.cancelImpact);
}

- (void)handleTouchMovedAt:(CGPoint)loc isRight:(BOOL)isRight {
    if (fabs(loc.y - self.startPoint.y) > 8.0 || fabs(loc.x - self.startPoint.x) > 8.0) {
        self.movedDuringTap = YES;
    }
    if (self.handleLocked) return;

    if (self.repositioningMode) {
        CGFloat H = self.bounds.size.height;
        self.config.handlePosition = fmax(0.15, fmin(0.88, loc.y / fmax(1.0, H)));
        [self applyConfig:self.config];
        return;
    }

    CGPoint delta = CGPointMake(loc.x - self.startPoint.x, loc.y - self.startPoint.y);
    CGFloat inwardX = isRight ? -delta.x : delta.x;
    CGFloat dist = hypot(fmax(0, inwardX), delta.y * 0.72);

    BOOL nowShort = (inwardX >= self.config.shortThreshold);
    BOOL nowLong = (dist >= self.config.longThreshold && inwardX >= self.config.shortThreshold);

    if (nowShort && !self.holdTimer) {
        __weak typeof(self) weakSelf = self;
        self.holdTimer = [NSTimer timerWithTimeInterval:5.0 repeats:NO block:^(NSTimer *timer) {
            [weakSelf enterRepositionMode];
        }];
        [[NSRunLoop mainRunLoop] addTimer:self.holdTimer forMode:NSRunLoopCommonModes];
    } else if (inwardX < 18.0) {
        [self cancelHoldTimer];
    }

    if (self.config.hapticsEnabled) {
        if (nowLong && !self.crossedLong) {
            self.crossedLong = YES;
            self.crossedShort = YES;
            OHOFireImpact(self.longImpact, 1.0);
        } else if (!nowLong && self.crossedLong) {
            self.crossedLong = NO;
            OHOFireImpact(self.shortImpact, 0.75);
        } else if (nowShort && !self.crossedShort) {
            self.crossedShort = YES;
            OHOFireImpact(self.shortImpact, 1.0);
        } else if (!nowShort && self.crossedShort) {
            self.crossedShort = NO;
            OHOFireImpact(self.cancelImpact, 0.6);
        }
    } else {
        self.crossedLong = nowLong;
        self.crossedShort = nowShort;
    }

    self.activeAction = [self actionForDelta:delta isRight:isRight isLong:nowLong];
    self.activeCustomAppBundleID = [self customAppForDelta:delta isRight:isRight isLong:nowLong];
    [self updateTeardropForStartY:self.startPoint.y delta:delta isRight:isRight isShort:nowShort isLong:nowLong];
}

- (void)handleTouchEndedCancelled:(BOOL)cancelled isRight:(BOOL)isRight {
    if (self.repositioningMode) {
        if (!cancelled && !self.movedDuringTap) {
            NSTimeInterval now = CACurrentMediaTime();
            if (self.lastRepositionTapTime > 0 && (now - self.lastRepositionTapTime) < 0.5) {
                [self finishRepositioningAndSave];
            } else {
                self.lastRepositionTapTime = now;
            }
        }
        return;
    }
    if (!cancelled && !self.movedDuringTap && self.config.doubleTapLockEnabled) {
        NSTimeInterval now = CACurrentMediaTime();
        if (self.lastRepositionTapTime > 0 && (now - self.lastRepositionTapTime) < 0.45) {
            self.lastRepositionTapTime = 0;
            [self hideTeardrop];
            [self handleDoubleTap:nil];
            return;
        }
        self.lastRepositionTapTime = now;
    }
    if (self.handleLocked) return;
    [self cancelHoldTimer];
    OHOActionType toRun = cancelled ? OHOActionNone : self.activeAction;
    NSString *customBid = self.activeCustomAppBundleID;
    [self hideTeardrop];
    if (toRun != OHOActionNone) {
        __weak typeof(self) weakSelf = self;
        [[OHOActionExecutor sharedExecutor] executeAction:toRun customAppBundleID:customBid onQuickTools:^{
            [weakSelf showQuickToolsNearY:weakSelf.startPoint.y isRight:isRight];
        }];
    }
}

- (void)updateTeardropForStartY:(CGFloat)startY delta:(CGPoint)delta isRight:(BOOL)isRight isShort:(BOOL)isShort isLong:(BOOL)isLong {
    CGFloat W = self.bounds.size.width;
    CGFloat inwardX = isRight ? -delta.x : delta.x;
    if (inwardX <= 4.0) {
        [self hideTeardrop];
        return;
    }

    // Turn the sidebar pill itself into the teardrop while dragging
    if (isRight) self.rightPillView.hidden = YES;
    else self.leftPillView.hidden = YES;

    // Keep the outer edge straight and sprout the teardrop seamlessly from the inner edge of the bar
    CGFloat barThick = 5.0;
    CGFloat edgeOuterX = isRight ? (W - 1.0) : 1.0;
    CGFloat edgeInnerX = isRight ? (W - 1.0 - barThick) : (1.0 + barThick);
    CGFloat maxPull = isLong ? 66.0 : 54.0;
    CGFloat pull = fmin(maxPull, fmax(16.0, inwardX * 0.48));
    CGFloat tipX = isRight ? (edgeInnerX - pull) : (edgeInnerX + pull);

    CGFloat barTopY = (isRight ? self.rightHandleView.frame.origin.y : self.leftHandleView.frame.origin.y) + 4.0;
    CGFloat barBotY = barTopY + (isRight ? self.rightPillView.frame.size.height : self.leftPillView.frame.size.height);
    CGFloat anchorY = fmax(barTopY + 24.0, fmin(barBotY - 24.0, startY));
    CGFloat maxDy = pull * 0.65;
    CGFloat dyClamped = fmax(-maxDy, fmin(maxDy, delta.y * 0.45));
    CGFloat tipY = anchorY + dyClamped;

    CGFloat halfH = isLong ? 46.0 : 38.0;
    CGFloat topJoinY = fmin(barTopY, anchorY - halfH);
    CGFloat botJoinY = fmax(barBotY, anchorY + halfH);
    CGFloat capR = barThick * 0.5;
    CGFloat capCX = (edgeOuterX + edgeInnerX) * 0.5;
    CGFloat R = isLong ? 21.0 : 17.5; // True circular head radius

    // Unified rounded-cap bar + seamless teardrop sprouting from the inner side of the bar
    UIBezierPath *path = [UIBezierPath bezierPath];
    if (isRight) {
        [path moveToPoint:CGPointMake(edgeOuterX, topJoinY + capR)];
        [path addArcWithCenter:CGPointMake(capCX, topJoinY + capR) radius:capR startAngle:0 endAngle:M_PI clockwise:NO];
        [path addLineToPoint:CGPointMake(edgeInnerX, anchorY - halfH)];
        [path addCurveToPoint:CGPointMake(tipX, tipY - R)
                controlPoint1:CGPointMake(edgeInnerX, anchorY - halfH * 0.45)
                controlPoint2:CGPointMake(tipX + R * 0.85, tipY - R)];
        [path addArcWithCenter:CGPointMake(tipX, tipY)
                        radius:R
                    startAngle:-M_PI_2
                      endAngle:M_PI_2
                     clockwise:NO];
        [path addCurveToPoint:CGPointMake(edgeInnerX, anchorY + halfH)
                controlPoint1:CGPointMake(tipX + R * 0.85, tipY + R)
                controlPoint2:CGPointMake(edgeInnerX, anchorY + halfH * 0.45)];
        [path addLineToPoint:CGPointMake(edgeInnerX, botJoinY - capR)];
        [path addArcWithCenter:CGPointMake(capCX, botJoinY - capR) radius:capR startAngle:M_PI endAngle:0 clockwise:NO];
    } else {
        [path moveToPoint:CGPointMake(edgeOuterX, topJoinY + capR)];
        [path addArcWithCenter:CGPointMake(capCX, topJoinY + capR) radius:capR startAngle:M_PI endAngle:0 clockwise:YES];
        [path addLineToPoint:CGPointMake(edgeInnerX, anchorY - halfH)];
        [path addCurveToPoint:CGPointMake(tipX, tipY - R)
                controlPoint1:CGPointMake(edgeInnerX, anchorY - halfH * 0.45)
                controlPoint2:CGPointMake(tipX - R * 0.85, tipY - R)];
        [path addArcWithCenter:CGPointMake(tipX, tipY)
                        radius:R
                    startAngle:-M_PI_2
                      endAngle:M_PI_2
                     clockwise:YES];
        [path addCurveToPoint:CGPointMake(edgeInnerX, anchorY + halfH)
                controlPoint1:CGPointMake(tipX - R * 0.85, tipY + R)
                controlPoint2:CGPointMake(edgeInnerX, anchorY + halfH * 0.45)];
        [path addLineToPoint:CGPointMake(edgeInnerX, botJoinY - capR)];
        [path addArcWithCenter:CGPointMake(capCX, botJoinY - capR) radius:capR startAngle:0 endAngle:M_PI clockwise:YES];
    }
    [path closePath];

    UIColor *accent = [self accentColor];
    UIColor *fg = [self onAccentColor];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if ((self.config.accentStyle == 5 || self.config.accentStyle == 7) && self.highContrastBackdrop) {
        self.teardropLayer.hidden = YES;
        [self configureBackdropLayer:self.highContrastBackdrop autoBW:(self.config.accentStyle == 7)];
        self.highContrastBackdrop.hidden = NO;
        self.highContrastBackdrop.frame = self.bounds;
        self.highContrastMask.path = path.CGPath;
    } else {
        if (self.highContrastBackdrop) self.highContrastBackdrop.hidden = YES;
        self.teardropLayer.hidden = NO;
        self.teardropLayer.path = path.CGPath;
        self.teardropLayer.fillColor = (isShort ? accent : [accent colorWithAlphaComponent:0.55]).CGColor;
    }

    if (isLong && self.activeAction != OHOActionNone) {
        self.longRingLayer.hidden = NO;
        UIBezierPath *ring = [UIBezierPath bezierPathWithArcCenter:CGPointMake(tipX, tipY) radius:R - 3.5 startAngle:0 endAngle:M_PI * 2 clockwise:YES];
        self.longRingLayer.path = ring.CGPath;
        self.longRingLayer.strokeColor = fg.CGColor;
    } else {
        self.longRingLayer.hidden = YES;
    }
    [CATransaction commit];

    NSString *sym = [OHOActionExecutor symbolNameForAction:self.activeAction];
    if (@available(iOS 13.0, *)) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        self.actionIconView.image = [[UIImage systemImageNamed:sym withConfiguration:cfg] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    BOOL isDynamicContrast = (self.config.accentStyle == 5 || self.config.accentStyle == 7);
    if (isDynamicContrast && self.iconContrastBackdrop && isShort) {
        // Mask a B/W-snapping CABackdropLayer with the SF Symbol so it always inverts the teardrop behind it!
        self.actionIconView.tintColor = [UIColor whiteColor];
        self.actionIconView.frame = CGRectMake(0, 0, 22, 22);
        self.actionIconView.hidden = YES;
        CALayer *maskLayer = [CALayer layer];
        maskLayer.frame = CGRectMake(0, 0, 22, 22);
        maskLayer.contents = (__bridge id)self.actionIconView.image.CGImage;
        maskLayer.contentsGravity = kCAGravityResizeAspect;
        self.iconContrastBackdrop.mask = maskLayer;
        self.iconContrastBackdrop.position = CGPointMake(tipX, tipY);
        self.iconContrastBackdrop.hidden = NO;
    } else {
        if (self.iconContrastBackdrop) self.iconContrastBackdrop.hidden = YES;
        self.actionIconView.tintColor = fg;
        self.actionIconView.center = CGPointMake(tipX, tipY);
        self.actionIconView.hidden = !isShort;
    }

    // Position label ABOVE the finger/teardrop so the thumb never covers it
    if (isShort && self.activeAction != OHOActionNone) {
        self.actionLabel.hidden = NO;
        self.actionLabel.text = [OHOActionExecutor titleForAction:self.activeAction];
        self.actionLabel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.84];
        self.actionLabel.textColor = [UIColor whiteColor];
        CGFloat labelX = isRight ? (tipX - 30.0) : (tipX + 30.0);
        CGFloat labelY = fmax(44.0, fmin(tipY, anchorY) - 52.0);
        self.actionLabel.center = CGPointMake(fmax(64.0, fmin(W - 64.0, labelX)), labelY);
    } else {
        self.actionLabel.hidden = YES;
    }
}

- (void)hideTeardrop {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.teardropLayer.hidden = YES;
    if (self.highContrastBackdrop) self.highContrastBackdrop.hidden = YES;
    if (self.iconContrastBackdrop) self.iconContrastBackdrop.hidden = YES;
    self.longRingLayer.hidden = YES;
    [CATransaction commit];
    self.actionIconView.hidden = YES;
    self.actionLabel.hidden = YES;
    self.rightPillView.hidden = NO;
    self.leftPillView.hidden = NO;
}

#pragma mark - Quick Tools Floating Popup

- (void)showQuickToolsNearY:(CGFloat)y isRight:(BOOL)isRight {
    if (!self.quickToolsBackdrop) {
        self.quickToolsBackdrop = [[UIView alloc] initWithFrame:self.bounds];
        self.quickToolsBackdrop.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissQuickTools)];
        tap.delegate = self;
        [self.quickToolsBackdrop addGestureRecognizer:tap];

        UIBlurEffect *blur = OHOChromeBlurEffect();
        self.quickToolsCard = [[UIVisualEffectView alloc] initWithEffect:blur];
        self.quickToolsCard.layer.cornerRadius = 24.0;
        self.quickToolsCard.layer.masksToBounds = YES;
        [self.quickToolsBackdrop addSubview:self.quickToolsCard];
        [self.rootViewController.view addSubview:self.quickToolsBackdrop];
    }

    for (UIView *v in [self.quickToolsCard.contentView.subviews copy]) {
        [v removeFromSuperview];
    }

    NSMutableArray *items = [NSMutableArray array];
    for (NSNumber *n in self.config.quickToolsActions) {
        if (n.integerValue != OHOActionNone && n.integerValue != OHOActionQuickTools) {
            [items addObject:n];
        }
    }
    if (!items.count) {
        [items addObjectsFromArray:@[@(OHOActionLockScreen), @(OHOActionScreenshot), @(OHOActionFlashlight), @(OHOActionRotationLock)]];
    }

    CGFloat btnSize = 54.0;
    CGFloat pad = 12.0;
    for (NSUInteger i = 0; i < items.count; i++) {
        OHOActionType act = [items[i] integerValue];
        NSInteger col = i % 2;
        NSInteger row = i / 2;
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.frame = CGRectMake(pad + col * (btnSize + pad), pad + row * (btnSize + pad), btnSize, btnSize);
        btn.layer.cornerRadius = 16.0;
        btn.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.18];
        btn.tag = act;
        if (@available(iOS 13.0, *)) {
            UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
            [btn setImage:[UIImage systemImageNamed:[OHOActionExecutor symbolNameForAction:act] withConfiguration:cfg] forState:UIControlStateNormal];
        } else {
            [btn setTitle:OHOFallbackGlyph([OHOActionExecutor symbolNameForAction:act]) forState:UIControlStateNormal];
            btn.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightMedium];
        }
        btn.tintColor = OHOColorLabel();
        [btn addTarget:self action:@selector(quickToolTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.quickToolsCard.contentView addSubview:btn];
    }

    NSInteger rows = (items.count + 1) / 2;
    CGFloat cardW = pad * 3 + btnSize * 2;
    CGFloat cardH = pad + rows * (btnSize + pad);
    CGFloat cardX = isRight ? (self.bounds.size.width - cardW - 18.0) : 18.0;
    CGFloat cardY = fmax(60.0, fmin(self.bounds.size.height - cardH - 40.0, y - cardH * 0.5));
    self.quickToolsCard.frame = CGRectMake(cardX, cardY, cardW, cardH);

    self.quickToolsBackdrop.hidden = NO;
    self.quickToolsBackdrop.alpha = 0.0;
    [UIView animateWithDuration:0.18 animations:^{
        self.quickToolsBackdrop.alpha = 1.0;
    }];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (gestureRecognizer.view == self.quickToolsBackdrop) {
        if (self.quickToolsCard && CGRectContainsPoint(self.quickToolsCard.frame, [touch locationInView:self.quickToolsBackdrop])) {
            return NO;
        }
    }
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return (gestureRecognizer.view == self.rightHandleView || gestureRecognizer.view == self.leftHandleView);
}

- (void)quickToolTapped:(UIButton *)sender {
    OHOFireImpact(self.shortImpact, 1.0);
    OHOActionType act = (OHOActionType)sender.tag;
    if (act == OHOActionScreenshot) {
        self.quickToolsBackdrop.alpha = 0.0;
        self.quickToolsBackdrop.hidden = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [[OHOActionExecutor sharedExecutor] executeAction:OHOActionScreenshot onQuickTools:nil];
        });
        return;
    }
    if (act == OHOActionLockScreen || act == OHOActionPreviousApp) {
        [self dismissQuickTools];
    }
    [[OHOActionExecutor sharedExecutor] executeAction:act onQuickTools:nil];
}

- (void)dismissQuickTools {
    [UIView animateWithDuration:0.15 animations:^{
        self.quickToolsBackdrop.alpha = 0.0;
    } completion:^(BOOL finished) {
        self.quickToolsBackdrop.hidden = YES;
    }];
}

@end

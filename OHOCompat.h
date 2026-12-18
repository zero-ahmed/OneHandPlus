#ifndef OHO_COMPAT_H
#define OHO_COMPAT_H

#import <UIKit/UIKit.h>

static inline UIColor *OHOColorLabel(void) {
    if (@available(iOS 13.0, *)) return [UIColor labelColor];
    return [UIColor blackColor];
}

static inline UIColor *OHOColorSecondaryLabel(void) {
    if (@available(iOS 13.0, *)) return [UIColor secondaryLabelColor];
    return [UIColor colorWithWhite:0.42 alpha:1.0];
}

static inline UIBlurEffect *OHOChromeBlurEffect(void) {
    if (@available(iOS 13.0, *)) {
        return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial];
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleExtraLight];
}

static inline void OHOPrepareImpact(id gen) {
    if (@available(iOS 10.0, *)) {
        if ([gen respondsToSelector:@selector(prepare)]) {
            [(UIImpactFeedbackGenerator *)gen prepare];
        }
    }
}

static inline void OHOFireImpact(id gen, CGFloat intensity) {
    if (@available(iOS 13.0, *)) {
        if (gen) [(UIImpactFeedbackGenerator *)gen impactOccurredWithIntensity:intensity];
    } else if (@available(iOS 10.0, *)) {
        if (gen) [(UIImpactFeedbackGenerator *)gen impactOccurred];
    }
}

static inline NSString *OHOFallbackGlyph(NSString *symbol) {
    if ([symbol isEqualToString:@"house.fill"]) return @"⌂";
    if ([symbol isEqualToString:@"square.stack.3d.up.fill"]) return @"⊞";
    if ([symbol isEqualToString:@"arrow.uturn.backward"]) return @"↶";
    if ([symbol isEqualToString:@"bell.fill"]) return @"🔔";
    if ([symbol isEqualToString:@"slider.horizontal.3"]) return @"☰";
    if ([symbol isEqualToString:@"arrow.down.to.line"]) return @"↓";
    if ([symbol isEqualToString:@"wrench.and.screwdriver.fill"]) return @"⚒";
    if ([symbol isEqualToString:@"camera.viewfinder"]) return @"◉";
    if ([symbol isEqualToString:@"lock.fill"]) return @"🔒";
    if ([symbol isEqualToString:@"flashlight.on.fill"]) return @"⚡";
    if ([symbol isEqualToString:@"lock.rotation"]) return @"↻";
    if ([symbol isEqualToString:@"playpause.fill"]) return @"⏯";
    if ([symbol isEqualToString:@"speaker.plus.fill"]) return @"+";
    if ([symbol isEqualToString:@"speaker.minus.fill"]) return @"−";
    if ([symbol isEqualToString:@"app.fill"]) return @"◻";
    return @"•";
}

#endif

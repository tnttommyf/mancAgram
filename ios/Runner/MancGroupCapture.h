#pragma once
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

// Best effort only. iOS has no public still-capture exclusion API for a
// Flutter layer. Operate on a detached, empty field, never the chat input.
// A successful return confirms the UIKit operation, not a black screenshot.
static inline BOOL MancApplyGroupCapture(CALayer * _Nonnull surface, BOOL enabled) {
    if (![NSThread isMainThread]) return NO;
    @try {
        UITextField *probe = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 80, 44)];
        probe.secureTextEntry = !enabled;
        [probe layoutIfNeeded];
        UIView *canvas = nil;
        for (UIView *part in probe.subviews) {
            if (![NSStringFromClass(part.class) hasSuffix:@"TextLayoutCanvasView"]) continue;
            if (canvas != nil) return NO;
            canvas = part;
        }
        if (!canvas || canvas.window || canvas.layer.delegate != canvas) return NO;

        CALayer *saved = canvas.layer;
        BOOL applied = NO;
        @try {
            // Do not move the Flutter view, its layers or its responders.
            [canvas setValue:surface forKey:@"layer"];
            if (canvas.layer == surface) {
                probe.secureTextEntry = enabled;
                applied = probe.isSecureTextEntry == enabled;
            }
        } @finally {
            [canvas setValue:saved forKey:@"layer"];
        }
        return applied && canvas.layer == saved;
    } @catch (NSException *exception) {
        // KVC exceptions cannot be handled by Swift do/catch.
        return NO;
    }
}

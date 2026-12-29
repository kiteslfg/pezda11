#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>

// --- tunables (дефолты, пока не сохранены настройки) ---
static const CGFloat kDefaultDeadHeight = 100.0;
static const BOOL kDefaultZeroBottomSafeArea = YES;

static NSString *const kPrefsDomain   = @"com.kai.deadzone";
static NSString *const kPrefsPathUser = @"/var/mobile/Library/Preferences/com.kai.deadzone.plist";
static NSString *const kPrefsPathJB   = @"/var/jb/var/mobile/Library/Preferences/com.kai.deadzone.plist";
static CFStringRef const kNotifyName  = CFSTR("com.kai.deadzone/prefsChanged");

static CGFloat gDeadHeight = kDefaultDeadHeight;
static BOOL gEnabled = YES;
static BOOL gZeroBottomSafeArea = kDefaultZeroBottomSafeArea;

static void deadzone_load_prefs(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kPrefsDomain);

    id enabledVal = CFBridgingRelease(CFPreferencesCopyValue(
        CFSTR("Enabled"), (__bridge CFStringRef)kPrefsDomain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    id heightVal = CFBridgingRelease(CFPreferencesCopyValue(
        CFSTR("DeadHeight"), (__bridge CFStringRef)kPrefsDomain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    id safeVal = CFBridgingRelease(CFPreferencesCopyValue(
        CFSTR("ZeroBottomSafeArea"), (__bridge CFStringRef)kPrefsDomain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost));

    // Fallback на прямое чтение plist, если процесс не получил значения через cfprefsd
    if (!enabledVal && !heightVal && !safeVal) {
        NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:kPrefsPathUser]
                          ?: [NSDictionary dictionaryWithContentsOfFile:kPrefsPathJB];
        if (dict) {
            enabledVal = dict[@"Enabled"];
            heightVal  = dict[@"DeadHeight"];
            safeVal    = dict[@"ZeroBottomSafeArea"];
        }
    }

    gEnabled = enabledVal ? [enabledVal boolValue] : YES;
    gZeroBottomSafeArea = safeVal ? [safeVal boolValue] : kDefaultZeroBottomSafeArea;

    if (heightVal) {
        CGFloat h = [heightVal doubleValue];
        if (h < 0.0) h = 0.0;
        if (h > 450.0) h = 450.0;
        gDeadHeight = h;
    } else {
        gDeadHeight = kDefaultDeadHeight;
    }
}

static UIInterfaceOrientation deadzone_orientation(UIWindow *win) {
    if (@available(iOS 13.0, *)) {
        if (win.windowScene) {
            return win.windowScene.interfaceOrientation;
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return UIApplication.sharedApplication.statusBarOrientation;
#pragma clang diagnostic pop
}

static CGRect deadzone_usable_bounds(CGRect full, UIInterfaceOrientation orient, CGFloat dead) {
    if (!gEnabled || dead <= 0.0) return full;
    CGRect r = full;
    switch (orient) {
        case UIInterfaceOrientationPortraitUpsideDown:
            r.origin.y += dead;
            r.size.height = MAX(0.0, r.size.height - dead);
            break;
        case UIInterfaceOrientationLandscapeLeft:
            r.size.width = MAX(0.0, r.size.width - dead);
            break;
        case UIInterfaceOrientationLandscapeRight:
            r.origin.x += dead;
            r.size.width = MAX(0.0, r.size.width - dead);
            break;
        case UIInterfaceOrientationPortrait:
        default:
            r.size.height = MAX(0.0, r.size.height - dead);
            break;
    }
    return r;
}

static CGRect deadzone_curtain_rect(CGRect full, UIInterfaceOrientation orient, CGFloat dead) {
    switch (orient) {
        case UIInterfaceOrientationPortraitUpsideDown:
            return CGRectMake(0.0, 0.0, full.size.width, dead);
        case UIInterfaceOrientationLandscapeLeft:
            return CGRectMake(full.size.width - dead, 0.0, dead, full.size.height);
        case UIInterfaceOrientationLandscapeRight:
            return CGRectMake(0.0, 0.0, dead, full.size.height);
        case UIInterfaceOrientationPortrait:
        default:
            return CGRectMake(0.0, full.size.height - dead, full.size.width, dead);
    }
}

static CGRect deadzone_clamp_rect(CGRect frame, UIWindow *win, CGFloat dead) {
    if (!gEnabled || dead <= 0.0) return frame;
    UIScreen *screen = win.screen ?: UIScreen.mainScreen;
    CGRect full = screen.bounds;
    if (CGRectIsEmpty(full)) return frame;

    UIInterfaceOrientation orient = deadzone_orientation(win);
    CGRect usable = deadzone_usable_bounds(full, orient, dead);

    CGRect clipped = CGRectIntersection(frame, usable);
    return CGRectIsNull(clipped) ? usable : clipped;
}

static BOOL deadzone_touch_blocked(UITouch *touch, CGFloat dead) {
    if (!gEnabled || dead <= 0.0 || !touch) return NO;
    UIWindow *win = touch.window;
    UIScreen *screen = win.screen ?: UIScreen.mainScreen;
    CGPoint pt = [touch locationInView:nil];
    CGPoint fixedPt = [screen.coordinateSpace convertPoint:pt toCoordinateSpace:screen.fixedCoordinateSpace];
    CGFloat fixedH = screen.fixedCoordinateSpace.bounds.size.height;
    return fixedPt.y >= (fixedH - dead);
}

@interface DeadZoneCurtainWindow : UIWindow
@end

@implementation DeadZoneCurtainWindow
- (void)deadzone_setup {
    self.backgroundColor = UIColor.blackColor;
    self.windowLevel = UIWindowLevelAlert + 500.0;
    self.userInteractionEnabled = YES;
    self.hidden = NO;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        [self deadzone_setup];
    }
    return self;
}
- (instancetype)initWithWindowScene:(UIWindowScene *)windowScene API_AVAILABLE(ios(13.0)) {
    if ((self = [super initWithWindowScene:windowScene])) {
        [self deadzone_setup];
    }
    return self;
}
- (BOOL)_canAffectStatusBarAppearance { return NO; }
- (BOOL)_isSecure { return YES; }
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    return CGRectContainsPoint(self.bounds, point) ? self : nil;
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {}
@end

static DeadZoneCurtainWindow *gCurtainWindow = nil;

static void deadzone_update_curtain(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gEnabled || gDeadHeight <= 0.0) {
            if (gCurtainWindow) {
                gCurtainWindow.hidden = YES;
            }
            return;
        }

        UIWindowScene *activeScene = nil;
        if (@available(iOS 13.0, *)) {
            for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
                if ([scene isKindOfClass:[UIWindowScene class]] &&
                    scene.activationState == UISceneActivationStateForegroundActive) {
                    activeScene = (UIWindowScene *)scene;
                    break;
                }
            }
        }

        if (!gCurtainWindow) {
            if (@available(iOS 13.0, *)) {
                if (activeScene) {
                    gCurtainWindow = [[DeadZoneCurtainWindow alloc] initWithWindowScene:activeScene];
                }
            }
            if (!gCurtainWindow) {
                gCurtainWindow = [[DeadZoneCurtainWindow alloc] initWithFrame:CGRectZero];
            }
        } else if (@available(iOS 13.0, *)) {
            if (activeScene && gCurtainWindow.windowScene != activeScene) {
                gCurtainWindow.windowScene = activeScene;
            }
        }

        UIScreen *screen = gCurtainWindow.screen ?: UIScreen.mainScreen;
        UIInterfaceOrientation orient = deadzone_orientation(gCurtainWindow);
        gCurtainWindow.frame = deadzone_curtain_rect(screen.bounds, orient, gDeadHeight);
        gCurtainWindow.hidden = NO;
    });
}

// Пересчёт всех открытых окон процесса при сдвиге ползунка на лету
static void deadzone_apply_all_windows(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSMutableArray<UIWindow *> *allWins = [NSMutableArray array];
        if (@available(iOS 13.0, *)) {
            for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
                if ([scene isKindOfClass:[UIWindowScene class]]) {
                    [allWins addObjectsFromArray:((UIWindowScene *)scene).windows];
                }
            }
        }
        for (UIWindow *win in allWins) {
            if ([win isKindOfClass:[DeadZoneCurtainWindow class]]) continue;
            UIScreen *screen = win.screen ?: UIScreen.mainScreen;
            CGRect target = deadzone_clamp_rect(screen.bounds, win, gDeadHeight);
            win.frame = target;
            [win setNeedsLayout];
            [win layoutIfNeeded];
        }
        deadzone_update_curtain();
    });
}

static void deadzone_prefs_callback(CFNotificationCenterRef center, void *observer,
                                    CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    deadzone_load_prefs();
    deadzone_apply_all_windows();
}

%hook UIWindow

- (instancetype)initWithFrame:(CGRect)frame {
    if ([self isKindOfClass:[DeadZoneCurtainWindow class]]) {
        return %orig;
    }
    return %orig(deadzone_clamp_rect(frame, self, gDeadHeight));
}

- (void)setFrame:(CGRect)frame {
    if ([self isKindOfClass:[DeadZoneCurtainWindow class]]) {
        %orig;
        return;
    }
    %orig(deadzone_clamp_rect(frame, self, gDeadHeight));
}

- (UIEdgeInsets)safeAreaInsets {
    UIEdgeInsets insets = %orig;
    if (!gEnabled || !gZeroBottomSafeArea || gDeadHeight <= 0.0 ||
        [self isKindOfClass:[DeadZoneCurtainWindow class]]) {
        return insets;
    }
    switch (deadzone_orientation(self)) {
        case UIInterfaceOrientationPortraitUpsideDown:
            insets.top = 0.0;
            break;
        case UIInterfaceOrientationLandscapeLeft:
            insets.right = 0.0;
            break;
        case UIInterfaceOrientationLandscapeRight:
            insets.left = 0.0;
            break;
        case UIInterfaceOrientationPortrait:
        default:
            insets.bottom = 0.0;
            break;
    }
    return insets;
}

%end

%hook UIApplication

- (void)sendEvent:(UIEvent *)event {
    if (gEnabled && gDeadHeight > 0.0 && event.type == UIEventTypeTouches) {
        NSSet<UITouch *> *touches = [event allTouches];
        if (touches.count > 0) {
            BOOL allBlocked = YES;
            for (UITouch *t in touches) {
                if (!deadzone_touch_blocked(t, gDeadHeight)) {
                    allBlocked = NO;
                    break;
                }
            }
            if (allBlocked) {
                return;
            }
        }
    }
    %orig;
}

%end

%ctor {
    deadzone_load_prefs();

    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        deadzone_prefs_callback,
        kNotifyName,
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );

    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    deadzone_load_prefs();
                    deadzone_update_curtain();
                }];
    [nc addObserverForName:UIDeviceOrientationDidChangeNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    deadzone_apply_all_windows();
                }];
}

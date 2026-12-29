#import "DZPRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <CoreFoundation/CoreFoundation.h>
#import <spawn.h>

extern char **environ;

static CFStringRef const kPrefsDomain = CFSTR("com.kai.deadzone");
static CFStringRef const kNotifyName  = CFSTR("com.kai.deadzone/prefsChanged");

@implementation DZPRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return [super readPreferenceValue:specifier];

    CFPreferencesAppSynchronize(kPrefsDomain);
    id val = CFBridgingRelease(CFPreferencesCopyValue(
        (__bridge CFStringRef)key, kPrefsDomain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return val ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (key) {
        CFPreferencesSetValue(
            (__bridge CFStringRef)key,
            (__bridge CFPropertyListRef)value,
            kPrefsDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost);
        CFPreferencesAppSynchronize(kPrefsDomain);
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            kNotifyName, NULL, NULL, YES);
    } else {
        [super setPreferenceValue:value specifier:specifier];
    }
}

- (void)respring {
    pid_t pid;
    const char *args[] = { "/var/jb/usr/bin/sbreload", NULL };
    if (posix_spawn(&pid, "/var/jb/usr/bin/sbreload", NULL, NULL, (char *const *)args, environ) != 0) {
        const char *fallback[] = { "/var/jb/usr/bin/killall", "-9", "SpringBoard", NULL };
        posix_spawn(&pid, "/var/jb/usr/bin/killall", NULL, NULL, (char *const *)fallback, environ);
    }
}

@end

THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = deadzoneprefs

deadzoneprefs_FILES = DZPRootListController.m
deadzoneprefs_FRAMEWORKS = UIKit
deadzoneprefs_PRIVATE_FRAMEWORKS = Preferences
deadzoneprefs_INSTALL_PATH = /Library/PreferenceBundles
deadzoneprefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk

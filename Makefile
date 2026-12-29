THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard Preferences

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DeadZone
DeadZone_FILES = Tweak.xm
DeadZone_CFLAGS = -fobjc-arc
DeadZone_FRAMEWORKS = UIKit CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += deadzoneprefs
include $(THEOS_MAKE_PATH)/aggregate.mk

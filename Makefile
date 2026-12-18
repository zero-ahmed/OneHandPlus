THEOS_PACKAGE_SCHEME ?= rootless
TARGET := iphone:clang:16.5:14.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = OneHandPlus

OneHandPlus_FILES = Tweak.x OHOOverlayWindow.m OHOActionExecutor.m
OneHandPlus_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unused-variable
OneHandPlus_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore AVFoundation MediaPlayer WebKit

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += OneHandPlusPrefs
include $(THEOS_MAKE_PATH)/aggregate.mk

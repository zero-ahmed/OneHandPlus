TARGET := iphone:clang:16.5:14.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = OneHandPlusPrefs

OneHandPlusPrefs_FILES = OHORootListController.m
OneHandPlusPrefs_FRAMEWORKS = UIKit Foundation
OneHandPlusPrefs_PRIVATE_FRAMEWORKS = Preferences
OneHandPlusPrefs_INSTALL_PATH = /Library/PreferenceBundles
OneHandPlusPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk

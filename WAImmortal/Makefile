ifeq ($(ROOTFUL),1)
TARGET := iphone:clang:latest:14.0
else
TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless
endif
INSTALL_TARGET_PROCESSES = WhatsApp WhatsAppSMB
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WAImmortal

WAImmortal_FILES = Tweak.x CoreHooks.x Settings.m JailedHook.m WAAntiRevokeStore.m WABannerHelpers.m
WAImmortal_CFLAGS = -DWAIMMORTAL_FULL=1 -fobjc-arc -Wall -fvisibility=hidden -Wno-deprecated-declarations -Wno-unused-function
WAImmortal_FRAMEWORKS = UIKit Foundation CoreFoundation CoreData CoreGraphics QuartzCore Photos LocalAuthentication Security

include $(THEOS_MAKE_PATH)/tweak.mk

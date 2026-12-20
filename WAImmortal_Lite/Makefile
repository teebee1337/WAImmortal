ifeq ($(ROOTFUL),1)
TARGET := iphone:clang:latest:14.0
else
TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless
endif
INSTALL_TARGET_PROCESSES = WhatsApp WhatsAppSMB
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WAImmortalLite

WAImmortalLite_FILES = Tweak.x ../WAImmortal/JailedHook.m
WAImmortalLite_CFLAGS = -fobjc-arc -Wall -fvisibility=hidden -Wno-deprecated-declarations -Wno-unused-function
WAImmortalLite_FRAMEWORKS = UIKit Foundation CoreFoundation CoreGraphics QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk

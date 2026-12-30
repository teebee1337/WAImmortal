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

WAImmortalLite_FILES = Tweak.x ../WAImmortal/JailedHook.m ../WAImmortal/WABannerHelpers.m .theos/CoreHooks.m
WAImmortalLite_CFLAGS = -fobjc-arc -Wall -fvisibility=hidden -Wno-deprecated-declarations -Wno-unused-function -I../WAImmortal
WAImmortalLite_FRAMEWORKS = UIKit Foundation CoreFoundation CoreGraphics QuartzCore Security

include $(THEOS_MAKE_PATH)/tweak.mk

# Generate shared Logos hooks before per-arch sub-makes (and after clean in `make clean package`).
before-all:: .theos/CoreHooks.m

.theos/CoreHooks.m: ../WAImmortal/CoreHooks.x
	@mkdir -p .theos
	@tmp="$@.tmp.$$$$" && $(THEOS)/bin/logos.pl $< > "$$tmp" && mv -f "$$tmp" "$@"

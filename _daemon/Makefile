# WALegacy background service (jailbreak only). Build separately:  cd _daemon && make package
TARGET := iphone:clang:10.3:6.0
ARCHS = armv7 arm64

include $(THEOS)/makefiles/common.mk

TOOL_NAME = walegacyd
walegacyd_FILES = main.c
walegacyd_CFLAGS = -w
walegacyd_FRAMEWORKS = CoreFoundation
walegacyd_INSTALL_PATH = /usr/libexec
walegacyd_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/tool.mk

before-package::
	@chmod 755 $(THEOS_STAGING_DIR)/DEBIAN/postinst $(THEOS_STAGING_DIR)/DEBIAN/prerm 2>/dev/null || true

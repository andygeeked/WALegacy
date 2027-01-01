# WALegacy background service (jailbreak only). Built as a subproject of the main package: "make package" in the parent folder.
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

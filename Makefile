APP_NAME := KIRITORI

BUNDLE_ID ?= net.mimoex.kiritori
VERSION ?= 0.1.0
BUILD_NUMBER ?= 1

DIST_DIR := dist
APP_BUNDLE := $(DIST_DIR)/$(APP_NAME).app
CONTENTS_DIR := $(APP_BUNDLE)/Contents
MACOS_DIR := $(CONTENTS_DIR)/MacOS
RESOURCES_DIR := $(CONTENTS_DIR)/Resources
INFO_PLIST := $(CONTENTS_DIR)/Info.plist

CODESIGN_IDENTITY ?=

.DEFAULT_GOAL := app

.PHONY: app clean


app:
	@echo "==> Building $(APP_NAME)"
	swift build -c release

	@echo "==> Creating $(APP_BUNDLE)"
	rm -rf "$(APP_BUNDLE)"
	mkdir -p "$(MACOS_DIR)" "$(RESOURCES_DIR)"

	@BIN_DIR="$$(swift build -c release --show-bin-path)"; \
		install -m 755 \
			"$$BIN_DIR/$(APP_NAME)" \
			"$(MACOS_DIR)/$(APP_NAME)"

	install -m 644 Info.plist "$(INFO_PLIST)"

	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleExecutable $(APP_NAME)" \
		"$(INFO_PLIST)"

	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleName $(APP_NAME)" \
		"$(INFO_PLIST)"

	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleDisplayName $(APP_NAME)" \
		"$(INFO_PLIST)"

	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleIdentifier $(BUNDLE_ID)" \
		"$(INFO_PLIST)"

	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleShortVersionString $(VERSION)" \
		"$(INFO_PLIST)"

	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleVersion $(BUILD_NUMBER)" \
		"$(INFO_PLIST)"

	@echo "==> Verifying Info.plist"
	plutil -lint "$(INFO_PLIST)"

	@echo "==> Code signing"
	@if [ -n "$(CODESIGN_IDENTITY)" ]; then \
		echo "    identity: $(CODESIGN_IDENTITY)"; \
		codesign \
			--force \
			--options runtime \
			--sign "$(CODESIGN_IDENTITY)" \
			"$(APP_BUNDLE)"; \
	else \
		echo "    identity: ad-hoc (-)"; \
		codesign \
			--force \
			--sign - \
			"$(APP_BUNDLE)"; \
	fi

	@echo "==> Verifying bundle"
	codesign \
		--verify \
		--strict \
		--verbose=2 \
		"$(APP_BUNDLE)"

	@echo
	@echo "Built: $(APP_BUNDLE)"


clean:
	swift package clean
	rm -rf "$(DIST_DIR)"
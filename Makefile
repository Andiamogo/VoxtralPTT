APP_NAME  := VoxtralPTT
DIST_DIR  := dist
DMG_TMP   := /tmp/voxtral-dmg
ARCH      := arm64
BUILD_REL := .build/$(ARCH)-apple-macosx/release
BUILD_DBG := .build/$(ARCH)-apple-macosx/debug

METAL_SRC := .build/checkouts/mlx-swift/Source/Cmlx/mlx-generated/metal
METAL_TMP := /tmp/voxtral-mlx-metal

BUNDLE_REL := $(BUILD_REL)/mlx-swift_Cmlx.bundle/Contents/Resources
BUNDLE_DBG := $(BUILD_DBG)/mlx-swift_Cmlx.bundle/Contents/Resources

APP_BUNDLE := $(DIST_DIR)/$(APP_NAME).app

.PHONY: build run app dmg metallib metallib-release resolve clean

# ── Dev build (debug, fast iteration) ─────────────────────────────────────────

build: resolve
	xcrun swift build
	$(MAKE) metallib

run: build
	xcrun swift run $(APP_NAME)

# ── Metal shaders ──────────────────────────────────────────────────────────────

resolve:
	xcrun swift package resolve

metallib:
	@echo "==> Compiling Metal shaders (debug)…"
	@mkdir -p $(METAL_TMP)
	@rm -f $(METAL_TMP)/*.air
	@for f in $(METAL_SRC)/*.metal; do \
		name=$$(basename "$$f" .metal); \
		xcrun metal -std=metal3.1 -I $(METAL_SRC) -c "$$f" -o $(METAL_TMP)/$$name.air 2>/dev/null; \
	done
	@xcrun metallib $(METAL_TMP)/*.air -o $(METAL_TMP)/default.metallib
	@mkdir -p $(BUNDLE_DBG)
	@cp $(METAL_TMP)/default.metallib $(BUNDLE_DBG)/default.metallib
	@echo "    → $(BUNDLE_DBG)/default.metallib"

metallib-release:
	@echo "==> Compiling Metal shaders (release)…"
	@mkdir -p $(METAL_TMP)
	@rm -f $(METAL_TMP)/*.air
	@for f in $(METAL_SRC)/*.metal; do \
		name=$$(basename "$$f" .metal); \
		xcrun metal -std=metal3.1 -I $(METAL_SRC) -c "$$f" -o $(METAL_TMP)/$$name.air 2>/dev/null; \
	done
	@xcrun metallib $(METAL_TMP)/*.air -o $(METAL_TMP)/default.metallib
	@mkdir -p $(BUNDLE_REL)
	@cp $(METAL_TMP)/default.metallib $(BUNDLE_REL)/default.metallib
	@echo "    → $(BUNDLE_REL)/default.metallib"

# ── Distribution ───────────────────────────────────────────────────────────────

app: resolve
	@echo "==> Building release binary…"
	xcrun swift build -c release
	$(MAKE) metallib-release
	@echo "==> Assembling $(APP_NAME).app…"
	@rm -rf $(APP_BUNDLE)
	@mkdir -p $(APP_BUNDLE)/Contents/MacOS
	@mkdir -p $(APP_BUNDLE)/Contents/Resources
	@cp $(BUILD_REL)/$(APP_NAME)              $(APP_BUNDLE)/Contents/MacOS/
	@cp Resources/Info.plist                  $(APP_BUNDLE)/Contents/Info.plist
	@cp Resources/AppIcon.icns                $(APP_BUNDLE)/Contents/Resources/
	@cp -r $(BUILD_REL)/mlx-swift_Cmlx.bundle $(APP_BUNDLE)/Contents/Resources/
	@echo "==> Signing (ad-hoc)…"
	@codesign --sign "VoxtralPTT-Dev" --force --deep --options runtime \
		--entitlements Resources/VoxtralPTT.entitlements \
		$(APP_BUNDLE)
	@echo "==> $(APP_BUNDLE) ready"

dmg: app
	@echo "==> Creating installer DMG…"
	@rm -f $(DIST_DIR)/$(APP_NAME).dmg
	@rm -rf $(DMG_TMP)
	@mkdir -p $(DMG_TMP)/staging
	@cp -r $(APP_BUNDLE) $(DMG_TMP)/staging/
	@ln -s /Applications $(DMG_TMP)/staging/Applications
	@echo "    → Configuring window layout…"
	@cp ~/.DS_Store "$(DMG_TMP)/staging/.DS_Store"
	@osascript Scripts/configure_dmg.applescript \
		"$(abspath $(DMG_TMP)/staging)" "$(APP_NAME).app"
	@python3 Scripts/patch_ds_store.py \
		"$(DMG_TMP)/staging/.DS_Store" 128
	@echo "    → Building DMG…"
	@hdiutil create -volname "$(APP_NAME)" \
		-srcfolder $(DMG_TMP)/staging \
		-ov -format UDRW -size 200m \
		$(DMG_TMP)/rw.dmg > /dev/null
	@hdiutil attach $(DMG_TMP)/rw.dmg \
		-mountpoint $(DMG_TMP)/mount -noverify > /dev/null
	@cp Resources/AppIcon.icns "$(DMG_TMP)/mount/.VolumeIcon.icns"
	@SetFile -a C "$(DMG_TMP)/mount"
	@hdiutil detach $(DMG_TMP)/mount > /dev/null
	@echo "    → Compressing…"
	@hdiutil convert $(DMG_TMP)/rw.dmg -format UDZO \
		-o $(DIST_DIR)/$(APP_NAME).dmg > /dev/null
	@rm -rf $(DMG_TMP)
	@echo "==> $(DIST_DIR)/$(APP_NAME).dmg ready"

# ── Housekeeping ───────────────────────────────────────────────────────────────

clean:
	xcrun swift package clean
	rm -rf $(DIST_DIR) $(METAL_TMP) $(DMG_TMP)

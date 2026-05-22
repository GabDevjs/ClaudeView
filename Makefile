APP_NAME    = ClaudeView
BUNDLE_ID   = com.claudeview.app
VERSION     = 1.0
BINARY      = claudeview
BUILD_DIR   = .build/release
APP_BUNDLE  = $(APP_NAME).app
DMG_NAME    = $(APP_NAME)-$(VERSION).dmg
PLIST_PATH  = $(HOME)/Library/LaunchAgents/$(BUNDLE_ID).plist

# ── Build ──────────────────────────────────────────────────────────────────────

build:
	swift build -c release

run:
	swift run

# ── .app bundle ────────────────────────────────────────────────────────────────

app: build
	@echo "→ Criando $(APP_BUNDLE)..."
	@rm -rf $(APP_BUNDLE)
	@mkdir -p $(APP_BUNDLE)/Contents/MacOS
	@mkdir -p $(APP_BUNDLE)/Contents/Resources
	@cp $(BUILD_DIR)/$(BINARY) $(APP_BUNDLE)/Contents/MacOS/$(BINARY)
	@chmod +x $(APP_BUNDLE)/Contents/MacOS/$(BINARY)
	@cp scripts/Info.plist $(APP_BUNDLE)/Contents/Info.plist
	@# Assinatura ad-hoc (sem Developer ID — suficiente para uso pessoal)
	@codesign --force --deep --sign - $(APP_BUNDLE)
	@echo "✓ $(APP_BUNDLE) pronto"

# ── DMG ────────────────────────────────────────────────────────────────────────

dmg: app
	@echo "→ Criando $(DMG_NAME)..."
	@rm -rf /tmp/$(APP_NAME)-staging $(DMG_NAME)
	@mkdir /tmp/$(APP_NAME)-staging
	@cp -r $(APP_BUNDLE) /tmp/$(APP_NAME)-staging/
	@ln -sf /Applications /tmp/$(APP_NAME)-staging/Applications
	@hdiutil create \
		-volname "$(APP_NAME) $(VERSION)" \
		-srcfolder /tmp/$(APP_NAME)-staging \
		-ov \
		-format UDZO \
		-fs HFS+ \
		$(DMG_NAME)
	@rm -rf /tmp/$(APP_NAME)-staging
	@echo "✓ $(DMG_NAME) criado em $(shell pwd)/$(DMG_NAME)"

# ── Launch Agent (dev local) ───────────────────────────────────────────────────

install: app
	@echo "→ Instalando como Launch Agent..."
	@sed "s|__BINARY_PATH__|$(shell pwd)/$(APP_BUNDLE)/Contents/MacOS/$(BINARY)|g" \
		scripts/launchagent.plist.template > $(PLIST_PATH)
	@launchctl unload $(PLIST_PATH) 2>/dev/null || true
	@launchctl load $(PLIST_PATH)
	@echo "✓ ClaudeView instalado e iniciado via $(APP_BUNDLE)"

uninstall:
	@launchctl unload $(PLIST_PATH) 2>/dev/null || true
	@rm -f $(PLIST_PATH)
	@pkill -x $(BINARY) 2>/dev/null || true
	@echo "✓ ClaudeView removido"

restart:
	@pkill -x $(BINARY) 2>/dev/null || true
	@launchctl unload $(PLIST_PATH) 2>/dev/null || true
	@launchctl load $(PLIST_PATH)
	@echo "✓ Reiniciado"

.PHONY: build run app dmg install uninstall restart

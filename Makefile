BUILD = build
APP = $(BUILD)/MXSwipe.app
BIN = $(APP)/Contents/MacOS/mxswipe
FLAGS = $(ARCHS) -mmacosx-version-min=12.0 -Wall -O2 -std=gnu11
.PHONY: all test release
all: $(BIN)
$(BIN): source/menu.m source/dock.m THIRD_PARTY_NOTICES.txt source/mxswipe.c source/mx.h source/smoothing.h source/AppInfo.plist.in tools/icon.m Makefile
	mkdir -p $(APP)/Contents/MacOS
	clang $(FLAGS) -c source/mxswipe.c -o $(BUILD)/engine.o
	clang $(FLAGS) -fobjc-arc -c source/menu.m -o $(BUILD)/menu.o
	clang $(FLAGS) -fobjc-arc -c source/dock.m -o $(BUILD)/dock.o
	clang $(FLAGS) $(BUILD)/dock.o $(BUILD)/engine.o $(BUILD)/menu.o -framework Cocoa -framework ServiceManagement -framework IOKit -framework ApplicationServices -o $(BIN)
	mkdir -p $(BUILD)/MXSwipe.iconset $(APP)/Contents/Resources
	clang -fobjc-arc tools/icon.m -framework Cocoa -o $(BUILD)/icon
	$(BUILD)/icon $(BUILD)/MXSwipe.iconset
	cp THIRD_PARTY_NOTICES.txt $(APP)/Contents/Resources/
	iconutil -c icns $(BUILD)/MXSwipe.iconset -o $(APP)/Contents/Resources/MXSwipe.icns
	cat source/AppInfo.plist.in > $(APP)/Contents/Info.plist
	plutil -lint $(APP)/Contents/Info.plist
	codesign --force --sign - $(APP)
	codesign --verify --strict --verbose=2 $(APP)
test:
	mkdir -p $(BUILD)
	$(CC) -std=gnu11 -DTEST -Wall -Wextra -pthread source/mxswipe.c -o $(BUILD)/tests -lm
	$(BUILD)/tests
	python3 test_agent.py
release: test all
	ditto -c -k --keepParent $(APP) $(BUILD)/MXSwipe.app.zip

.PHONY: dmg signed-dmg publish
dmg:
	bash tools/package.sh local
signed-dmg:
	bash tools/package.sh signed
publish:
	bash tools/release.sh

.PHONY: try-smooth try-classic try-menu preview
preview: $(BIN)
	@if pgrep -ix mxswipe >/dev/null; then echo 'Quit MXSwipe from the menu bar first.'; exit 1; fi
	@echo "macOS $$(sw_vers -productVersion) · Hold the top button and move sideways. Ctrl+C to quit."
try-smooth: preview
	$(BIN) smooth
try-classic: preview
	$(BIN) run 55
try-menu: preview
	@echo "Choose Swipe Mode in the mouse menu. Quit MXSwipe there to exit."
	$(BIN)

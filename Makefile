.PHONY: build test lint lint-staged hooks coverage app run install dmg appstore icon ipad-install ipad-simulator \
	ipad-uitests iphone-simulator iphone-uitests clean

build:
	swift build

test:
	swift test

lint:
	swiftlint --strict --quiet

# Lints as CI does, and fails only for the staged files. The pre-commit hook runs it.
lint-staged:
	@scripts/lint-staged.sh

# Turns on the pre-commit hook in .githooks for this clone and all its worktrees.
hooks:
	git config core.hooksPath .githooks

# Runs the tests and fails when PluckKit's line or region coverage is below 80%.
coverage:
	scripts/coverage.sh

app:
	scripts/build-app.sh

run: app
	open build/Pluck.app

# Builds the app and moves it to /Applications, replacing an earlier copy.
install:
	scripts/build-app.sh --install

dmg: app
	scripts/make-dmg.sh

# Builds the Mac App Store package, build/appstore/Pluck.pkg (see scripts/build-app.sh for the variables).
appstore:
	swift package resolve
	CHANNEL=appstore scripts/build-app.sh

# Builds the iPad app and installs it on a connected iPad. IPAD names the iPad.
ipad-install:
	scripts/install-ipad.sh

# Builds the iPad app and starts it in a simulator. IPAD_SIMULATOR names the simulator.
ipad-simulator:
	scripts/run-ipad-simulator.sh

# Runs the iPad UI tests, which screenshot both orientations, with tabletop-kit's script (tabletop-kit#86). Its
# header lists the settings: IPAD_SIMULATOR, ONLY (such as "LayoutUITests/testInspectorInLandscape") and CI_SIMULATOR.
# The result bundle is ios/build/UITests.xcresult.
UITESTS = .build/checkouts/tabletop-kit/scripts/run-ipad-uitests.sh
UITEST_ARGS = ios/Pluck.xcodeproj Pluck-iPad PluckUITests CODE_SIGNING_ALLOWED=NO

ipad-uitests: kit-scripts
	$(UITESTS) $(UITEST_ARGS)

# The same app in an iPhone simulator, and its UI tests there.
iphone-simulator:
	SIMULATOR_FAMILY=iPhone scripts/run-ipad-simulator.sh

iphone-uitests: kit-scripts
	SIMULATOR_FAMILY=iPhone $(UITESTS) $(UITEST_ARGS)

# Checks out the kit release Package.swift asks for, for its scripts: an old .build would run an older kit's.
.PHONY: kit-scripts
kit-scripts:
	swift package resolve

# Redraws Resources/AppIcon.icns and the iPad's icon from scripts/make-icon.swift.
icon:
	scripts/make-icon.sh

# Archives the app for the App Store and exports build/ipad/export/*.ipa, versioned from git. Upload it with
# `make testflight`.
.PHONY: ipad-archive testflight
ipad-archive: kit-scripts
	.build/checkouts/tabletop-kit/scripts/archive-ios.sh ios/Pluck.xcodeproj Pluck-iPad build/ipad

# Uploads the newest build (the .ipa from ipad-archive or the .pkg from appstore) to TestFlight, with this release's
# notes from the tableside-store checkout next to this repository (TABLESIDE_STORE).
TABLESIDE_STORE ?= ../tableside-store
TESTFLIGHT_NOTES = $(TABLESIDE_STORE)/pluck/testflight/what-to-test.txt
TESTFLIGHT_BUILD ?= $(shell ls -t build/ipad/export/*.ipa build/appstore/*.pkg 2>/dev/null | head -n 1)
testflight: kit-scripts
	@test -f "$(TESTFLIGHT_NOTES)" || { echo "testflight failed: $(TESTFLIGHT_NOTES) not found; set TABLESIDE_STORE"; exit 1; }
	@test -n "$(TESTFLIGHT_BUILD)" || { echo "testflight failed: no build; run make ipad-archive or make appstore"; exit 1; }
	.build/checkouts/tabletop-kit/scripts/testflight.sh io.github.scooper4711.Pluck "$(TESTFLIGHT_BUILD)" "$(TESTFLIGHT_NOTES)"

clean:
	rm -rf .build build coverage ios/build

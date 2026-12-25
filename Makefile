.PHONY: build test lint lint-staged hooks coverage app run install dmg appstore icon ipad-install ipad-simulator ipad-uitests iphone-uitests clean

build:
	swift build

test:
	swift test

lint:
	swiftlint --strict --quiet

# What the pre-commit hook runs: fails only for problems in the files the commit holds.
lint-staged:
	@scripts/lint-staged.sh

# Turns on the pre-commit hook in .githooks for this clone and all its worktrees.
hooks:
	git config core.hooksPath .githooks

# Runs the tests and fails when MapsmithCore's line or region coverage is below 80%.
coverage:
	scripts/coverage.sh

app:
	scripts/build-app.sh

run: app
	open "build/Mapsmith.app"

# Builds the app and moves it to /Applications, replacing an earlier copy.
install:
	scripts/build-app.sh --install

dmg: app
	scripts/make-dmg.sh

# Builds the Mac App Store package, build/appstore/Mapsmith.pkg (see scripts/build-app.sh for the variables).
appstore:
	swift package resolve
	CHANNEL=appstore scripts/build-app.sh

# Builds the iPad app and installs it on a connected iPad. IPAD names the iPad.
ipad-install:
	scripts/install-ipad.sh

# Builds the iPad app and starts it in a simulator. IPAD_SIMULATOR names the simulator.
ipad-simulator:
	scripts/run-ipad-simulator.sh

# Runs the iPad UI tests, which screenshot the window in both orientations, with tabletop-kit's script. Its header lists
# the settings, such as IPAD_SIMULATOR and ONLY. The result bundle is ios/build/UITests.xcresult. The packages are
# resolved first, so that after a kit update the script isn't the old version's.
UITESTS = .build/checkouts/tabletop-kit/scripts/run-ipad-uitests.sh
UITEST_ARGUMENTS = ios/Mapsmith.xcodeproj Mapsmith-iPad MapsmithUITests CODE_SIGNING_ALLOWED=NO

ipad-uitests:
	swift package resolve
	$(UITESTS) $(UITEST_ARGUMENTS)

iphone-uitests:
	swift package resolve
	SIMULATOR_FAMILY=iPhone $(UITESTS) $(UITEST_ARGUMENTS)

# Redraws Resources/AppIcon.icns and the iPad's icon from scripts/make-icon.swift.
icon:
	scripts/make-icon.sh

# Archives the app for the App Store and exports build/ipad/export/*.ipa, versioned from git. Upload it with
# `make testflight`.
.PHONY: ipad-archive testflight
ipad-archive:
	swift package resolve
	.build/checkouts/tabletop-kit/scripts/archive-ios.sh ios/Mapsmith.xcodeproj Mapsmith-iPad build/ipad

# Uploads the newest build (the .ipa from ipad-archive or the .pkg from appstore) to TestFlight, with this release's
# notes from the tableside-store checkout next to this repository (TABLESIDE_STORE).
TABLESIDE_STORE ?= ../tableside-store
TESTFLIGHT_NOTES = $(TABLESIDE_STORE)/mapsmith/testflight/what-to-test.txt
TESTFLIGHT_BUILD ?= $(shell ls -t build/ipad/export/*.ipa build/appstore/*.pkg 2>/dev/null | head -n 1)
testflight:
	@test -f "$(TESTFLIGHT_NOTES)" || { echo "testflight failed: $(TESTFLIGHT_NOTES) not found; set TABLESIDE_STORE"; exit 1; }
	@test -n "$(TESTFLIGHT_BUILD)" || { echo "testflight failed: no build; run make ipad-archive or make appstore"; exit 1; }
	swift package resolve
	.build/checkouts/tabletop-kit/scripts/testflight.sh io.github.scooper4711.Mapsmith "$(TESTFLIGHT_BUILD)" "$(TESTFLIGHT_NOTES)"

clean:
	rm -rf .build build coverage ios/build

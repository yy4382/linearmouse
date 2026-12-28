BUILD_DIR = $(CURDIR)/build
ARCHIVE_PATH = $(CURDIR)/build/LinearMouse.xcarchive
TARGET_DIR = $(CURDIR)/build/target
TARGET_DMG = $(CURDIR)/build/LinearMouseNS.dmg
XCODEBUILD_ARGS ?=

all: configure clean lint test package

configure: Signing.xcconfig Version.xcconfig .git/hooks/pre-commit

configure-release: configure Release.xcconfig

Signing.xcconfig:
	@./Scripts/configure-code-signing

Version.xcconfig:
	@./Scripts/configure-version

Release.xcconfig:
	@./Scripts/configure-release

.git/hooks/pre-commit:
	cp ./Scripts/pre-commit $@

clean:
	rm -fr build

lint:
	swiftformat --lint .
	swiftlint .

test: hidpp-test gesturekit-test dockkit-test pointerkit-test
	xcodebuild test -project LinearMouse.xcodeproj -scheme LinearMouse $(XCODEBUILD_ARGS)

hidpp-test:
	swift test --package-path Modules/HIDPP

gesturekit-test:
	swift test --package-path Modules/GestureKit

dockkit-test:
	swift test --package-path Modules/DockKit

pointerkit-test:
	swift test --package-path Modules/PointerKit

package: $(TARGET_DMG)

# Use the local signing identity without storing a team ID in the repository.
local: DEVELOPMENT_TEAM ?= $(shell security find-identity -v -p codesigning | sed -nE '/Developer ID Application:/s/.*\(([A-Z0-9]{10})\)".*/\1/p' | head -1)
local: XCODEBUILD_ARGS += -configuration Release -destination 'generic/platform=macOS' \
	-onlyUsePackageVersionsFromResolvedFile ARCHS=$$(uname -m) CODE_SIGN_STYLE=Manual \
	CODE_SIGN_IDENTITY="Developer ID Application" DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" \
	ASSETCATALOG_COMPILER_APPICON_NAME=AppIcon MARKETING_VERSION=0.14.0 CURRENT_PROJECT_VERSION=$$(git rev-list --count HEAD)
local: $(BUILD_DIR)/Release/LinearMouseNS.app
	codesign --verify --deep --strict '$<'
	codesign -dv --verbose=2 '$<' 2>&1 | grep '^Authority=Developer ID Application:'

# Only this explicit step submits the signed app to Apple's notary service.
notarize:
	codesign --verify --deep --strict '$(BUILD_DIR)/Release/LinearMouseNS.app'
	codesign -dv --verbose=2 '$(BUILD_DIR)/Release/LinearMouseNS.app' 2>&1 | grep '^Authority=Developer ID Application:'
	ditto -c -k --keepParent '$(BUILD_DIR)/Release/LinearMouseNS.app' '$(BUILD_DIR)/LinearMouseNS.zip'
	asc notarization submit --file '$(BUILD_DIR)/LinearMouseNS.zip' --wait
	asc notarization staple --file '$(BUILD_DIR)/Release/LinearMouseNS.app' --confirm

.PHONY: local notarize $(BUILD_DIR)/Release/LinearMouseNS.app
$(BUILD_DIR)/Release/LinearMouseNS.app:
	xcodebuild archive -project LinearMouse.xcodeproj -scheme LinearMouse -archivePath '$(ARCHIVE_PATH)' $(XCODEBUILD_ARGS)
	xcodebuild -exportArchive -archivePath '$(ARCHIVE_PATH)' -exportOptionsPlist ExportOptions.plist -exportPath '$(BUILD_DIR)/Release'

$(TARGET_DMG): $(BUILD_DIR)/Release/LinearMouseNS.app
	rm -rf '$(TARGET_DIR)'
	rm -f '$(TARGET_DMG)'
	mkdir '$(TARGET_DIR)'
	cp -a '$(BUILD_DIR)/Release/LinearMouseNS.app' '$(TARGET_DIR)'
	ln -s /Applications '$(TARGET_DIR)/'
	hdiutil create -format UDBZ -srcfolder '$(TARGET_DIR)/' -volname LinearMouseNS '$(TARGET_DMG)'

prepublish: package
	@./Scripts/sign-and-notarize

.PHONY: all configure test hidpp-test gesturekit-test dockkit-test pointerkit-test build clean package

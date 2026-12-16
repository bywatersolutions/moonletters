# A stable signing identity keeps the Accessibility grant across rebuilds. Use SIGN_IDENTITY=- for ad hoc signing.
SIGN_IDENTITY ?= Developer ID Application: ByWater Solutions, LLC (46LCYCHVHM)
APP := build/Moonletters.app
NOTARY_PROFILE ?= bywater-notary
VERSION := $(shell /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
ZIP := build/Moonletters-$(VERSION).zip

.PHONY: build test app run install notarize clean

build:
	swift build -c release

test:
	swift test

app: build
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp Info.plist $(APP)/Contents/
	cp .build/release/Moonletters $(APP)/Contents/MacOS/
	cp Resources/emoji.json Resources/GEMOJI_LICENSE $(APP)/Contents/Resources/
	xattr -cr $(APP)
	codesign --force --options runtime --sign "$(SIGN_IDENTITY)" $(APP)

run: app
	pkill -x Moonletters && sleep 1 || true
	open $(APP)

install: app
	pkill -x Moonletters && sleep 1 || true
	rm -rf /Applications/Moonletters.app
	cp -R $(APP) /Applications/
	open /Applications/Moonletters.app

# Has Apple check the signed app, staples the result to it, and zips it for download.
# One-time setup: xcrun notarytool store-credentials bywater-notary --apple-id <apple id> --team-id 46LCYCHVHM
notarize: app
	rm -f $(ZIP)
	ditto -c -k --keepParent $(APP) $(ZIP)
	xcrun notarytool submit $(ZIP) --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple $(APP)
	rm $(ZIP)
	ditto -c -k --keepParent $(APP) $(ZIP)
	spctl --assess --type execute --verbose $(APP)

clean:
	rm -rf .build build

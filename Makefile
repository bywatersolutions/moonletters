# A stable signing identity keeps the Accessibility grant across rebuilds. Use SIGN_IDENTITY=- for ad hoc signing.
SIGN_IDENTITY ?= Developer ID Application: ByWater Solutions, LLC (46LCYCHVHM)
APP := build/Moonletters.app

.PHONY: build test app run install clean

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

clean:
	rm -rf .build build

APP_NAME := Nimaz
EXECUTABLE := NimazApp
CONFIGURATION := release
BUNDLE := .build/$(APP_NAME).app
INSTALL_DIR := $(HOME)/Applications

.PHONY: app run install verify-app clean

app:
	swift build --configuration $(CONFIGURATION)
	@set -eu; \
	BIN_PATH="$$(swift build --configuration $(CONFIGURATION) --show-bin-path)"; \
	rm -rf "$(BUNDLE)"; \
	mkdir -p "$(BUNDLE)/Contents/MacOS" "$(BUNDLE)/Contents/Resources/ThirdPartyNotices"; \
	cp "$$BIN_PATH/$(EXECUTABLE)" "$(BUNDLE)/Contents/MacOS/$(EXECUTABLE)"; \
	cp Packaging/Info.plist "$(BUNDLE)/Contents/Info.plist"; \
	cp ThirdPartyNotices/Adhan-LICENSE.txt "$(BUNDLE)/Contents/Resources/ThirdPartyNotices/Adhan-LICENSE.txt"; \
	codesign --force --sign - --timestamp=none "$(BUNDLE)"

run: app
	open "$(BUNDLE)"

verify-app: app
	sh Scripts/verify-bundle.sh "$(BUNDLE)"

install: app
	@set -eu; \
	mkdir -p "$(INSTALL_DIR)"; \
	rm -rf "$(INSTALL_DIR)/$(APP_NAME).app"; \
	ditto "$(BUNDLE)" "$(INSTALL_DIR)/$(APP_NAME).app"

clean:
	swift package clean

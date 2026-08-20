.PHONY: app install uninstall run clean

## Build Tuck.app into ./build
app:
	@scripts/build-app.sh

## Build, then copy to /Applications and launch
install: app
	@scripts/install.sh

## Remove the installed copy
uninstall:
	@osascript -e 'tell application "Tuck" to quit' >/dev/null 2>&1 || true
	@pkill -x Tuck >/dev/null 2>&1 || true
	@rm -rf /Applications/Tuck.app
	@echo "Removed /Applications/Tuck.app"

## Run the app straight from ./build without installing
run: app
	@pkill -x Tuck >/dev/null 2>&1 || true
	@open build/Tuck.app

clean:
	@rm -rf .build build
	@echo "Cleaned"

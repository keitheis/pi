# Builds the Debug Pi Roam Dev.app (the dev variant) and runs it in the foreground against a Pi Roam server from this
# checkout. See README.md.
#
#   make run          start the default Pi in the background unless it runs, then the app (Ctrl-C quits the app)
#   make run PI=...   the same for the Pi of that name (pi-roam --pi); the app lists it, pick it in the window's
#                     switcher
#   make start        only start the Pi;  make stop: stop it;  make status: whether it runs
#
# The Pi outlives the app: the app only connects to it, so quitting the app leaves it running (make stop ends it).

CHECKOUT ?= $(abspath ../roam)
REPO_ROOT := $(abspath $(CHECKOUT)/../..)
# PI_ROAM_NODE as the UI tests take it, else Homebrew's node@26 when installed (in /opt/homebrew on Apple silicon, in
# /usr/local on an Intel Mac), else the PATH's.
HOMEBREW_NODE := $(firstword $(wildcard /opt/homebrew/opt/node@26/bin/node /usr/local/opt/node@26/bin/node))
NODE ?= $(or $(PI_ROAM_NODE),$(HOMEBREW_NODE),node)
PI ?=

APP_BIN := build/dd/Build/Products/Debug/Pi Roam Dev.app/Contents/MacOS/Pi Roam Dev
PI_ROAM = cd "$(CHECKOUT)" && $(NODE) --conditions=source --disable-warning=ExperimentalWarning src/bin.ts
PI_ARGS = $(if $(PI),--pi "$(PI)")

.PHONY: build run start stop status checkout-ready clean

# xcodebuild needs Xcode: when xcode-select names the Command Line Tools, use /Applications/Xcode.app.
ifeq ($(DEVELOPER_DIR),)
ifneq ($(findstring CommandLineTools,$(shell xcode-select -p 2>/dev/null)),)
export DEVELOPER_DIR := $(wildcard /Applications/Xcode.app/Contents/Developer)
endif
endif

# For this Mac: arm64 on Apple silicon, x86_64 on an Intel Mac.
build:
	xcodebuild -scheme Pi -destination 'platform=macOS,arch=$(shell uname -m)' -derivedDataPath build/dd -quiet build

# Pi Roam needs Node 26.15.1 or newer and the checkout's dependencies; without them the Pi would never answer.
checkout-ready:
	@$(NODE) -e 'const [a,b,c]=process.versions.node.split(".").map(Number);process.exit(a>26||(a===26&&(b>15||(b===15&&c>=1)))?0:1)' \
		|| { echo "Pi Roam needs Node 26.15.1 or newer ($(NODE) is $$($(NODE) --version)); pass NODE=<path>"; exit 1; }
	@test -d "$(REPO_ROOT)/node_modules" || { echo "Run in $(REPO_ROOT): npm ci --ignore-scripts"; exit 1; }

start: checkout-ready
	$(PI_ROAM) start $(PI_ARGS)

stop:
	$(PI_ROAM) stop $(PI_ARGS)

status:
	$(PI_ROAM) status $(PI_ARGS)

run: build start
	"$(APP_BIN)"

clean:
	rm -rf build

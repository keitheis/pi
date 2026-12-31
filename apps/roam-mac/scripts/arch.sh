# shellcheck shell=bash
# The Macs the app is built for (README, "Intel Macs"), sourced by the scripts that assemble, build, sign, pack or
# check the app. PI_ARCH names them as Apple's tools do (`uname -m`, xcodebuild's ARCHS, `lipo -archs`): arm64 (unset:
# arm64), Apple silicon, the app CI builds and publishes, or x86_64, Intel, a local build. An app is of one
# architecture, as it carries one Node:
#
#   arch     arm64 or x86_64
#   system   `darwin-arm64` or `darwin-x64`: these Macs in Pi Roam's pieces (apps/roam/docs/install.md), which name the
#            app's Node, esbuild and pi-env daemon, and the list of the payload's code (scripts/pins/)

# Sets the variables above from PI_ARCH; fails, saying why, for any other architecture.
# shellcheck disable=SC2034 # the variables are the sourcing script's
load_arch() {
	arch="${PI_ARCH:-arm64}"
	case "$arch" in
		arm64) system=darwin-arm64 ;;
		x86_64) system=darwin-x64 ;;
		*) echo "arch: PI_ARCH is $arch, not arm64 or x86_64" >&2 && return 1 ;;
	esac
}

# Apply the same deployment target to the app, PiKit and the packaged test runner. Preserve SwiftPM's
# compilation conditions: its generated image resources use SWIFT_PACKAGE to find the bundle.
build_for_arch() {
	if [ "$arch" = x86_64 ]; then
		set -- "$@" MACOSX_DEPLOYMENT_TARGET=15.8 'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) PI_SEQUOIA'
	fi
	xcodebuild "$@"
}

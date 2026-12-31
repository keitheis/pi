# shellcheck shell=bash
# shellcheck disable=SC2154 # lib.sh's variables ($scratch): test-scripts.sh sources it first
# scripts/dmg.sh writes build/dist/<the variant's file name>.dmg, where the release workflow takes it, holding the app
# and the link to Applications on a volume named after the app, and an app for Intel Macs into a DMG named for them,
# refusing an app of the other architecture: a copy of the script in a tree of its own, so nothing is written into this
# checkout, on an app holding Sparkle signed ad hoc (lib.sh).

# What a copy of dmg.sh in $scratch/tree says of a signed app of architecture $1 at $scratch/app, with the environment
# given after it.
dmg() {
	local architecture="$1"
	shift
	mkdir -p "$scratch/tree/scripts" "$scratch/tree/Config"
	cp scripts/dmg.sh scripts/signing-identity.sh scripts/variant.sh scripts/arch.sh scripts/bounded \
		"$scratch/tree/scripts/"
	cp Config/App.xcconfig "$scratch/tree/Config/"
	sparkle_app "$scratch/app/Pi Roam Dev.app"
	echo 'int main(void) { return 0; }' >"$scratch/main.c"
	cc -arch "$architecture" -o "$scratch/app/Pi Roam Dev.app/Contents/MacOS/Pi Roam Dev" "$scratch/main.c"
	sign_sparkle_app "$scratch/app/Pi Roam Dev.app"
	env "$@" "$scratch/tree/scripts/dmg.sh" "$scratch/app/Pi Roam Dev.app"
}

test_it_writes_build_dist_pi_roam_dev_dmg() {
	local held name
	expect_success dmg arm64 >/dev/null
	[ -f "$scratch/tree/build/dist/Pi-Roam-Dev.dmg" ] || fail "no DMG at build/dist/Pi-Roam-Dev.dmg"
	mkdir "$scratch/volume"
	hdiutil attach -quiet -nobrowse -readonly -noautoopen -mountpoint "$scratch/volume" \
		"$scratch/tree/build/dist/Pi-Roam-Dev.dmg"
	held="$(cd "$scratch/volume" && find . -mindepth 1 -maxdepth 1 | LC_ALL=C sort | tr '\n' ' ')"
	name="$(diskutil info "$scratch/volume" | sed -n 's/^ *Volume Name: *//p')"
	hdiutil detach -quiet "$scratch/volume" || hdiutil detach -quiet -force "$scratch/volume"
	[ "$held" = "./Applications ./Pi Roam Dev.app " ] || fail "the DMG holds $held"
	[ "$name" = "Pi Roam Dev" ] || fail "the volume is named $name"
}

test_an_app_for_intel_macs_goes_into_a_dmg_named_for_them() {
	expect_success dmg x86_64 PI_ARCH=x86_64 >/dev/null
	[ "$(ls -A "$scratch/tree/build/dist")" = Pi-Roam-Dev-x86_64.dmg ] ||
		fail "build/dist holds: $(ls -A "$scratch/tree/build/dist")"
}

test_an_app_of_the_other_architecture_is_refused() {
	expect_failure "is no app of x86_64 (PI_ARCH)" dmg arm64 PI_ARCH=x86_64
	[ -z "$(ls -A "$scratch/tree/build/dist")" ] || fail "build/dist holds: $(ls -A "$scratch/tree/build/dist")"
}

#!/usr/bin/env bash
# Experimental Android arm64 build recipe.
#
# ui2 HEAD does not yet ship a JNI/APK launcher, so this produces a native
# arm64 executable for a rooted device / Termux-style environment, not an
# installable APK. See ROADMAP.md v0.2 for APK packaging.
set -euo pipefail

NDK="${ANDROID_NDK_HOME:-${ANDROID_NDK_LATEST_HOME:-}}"
if [ -z "$NDK" ]; then
	echo "Set ANDROID_NDK_HOME to your Android NDK" >&2
	exit 1
fi

CC="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang"
mkdir -p "$HOME/.vmodules"
git clone --depth 1 https://github.com/vlang/ui2.git "$HOME/.vmodules/ui2"

# Work around two ui2 HEAD issues that are fixed on V's side only on desktop:
sed -i 's/uint(buf.len - done)/u32(buf.len - done)/' "$HOME/.vmodules/ui2/ui/font_android.c.v"
sed -i 's/g_gg_app\.scheduler\.invalidate(\.paint)/request_refresh()/' "$HOME/.vmodules/ui2/ui/file_dialog_android.c.v"

CFLAGS="-DSOKOL_GLES3" \
	ar rcs libpthread.a
CFLAGS="-DSOKOL_GLES3" LDFLAGS="-L$PWD -lGLESv2 -lEGL -llog -landroid" \
	v -enable-globals -gc none -os android -arch arm64 -cc "$CC" \
	-d ui2_custom_rendering -o bubbleupnp-v-android-arm64 .

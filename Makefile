.PHONY: all windows linux macos native-macos android ios test fmt check run clean

all:
	v -d ui2_custom_rendering -o bubbleupnp-v .

windows:
	v -d ui2_custom_rendering -o bubbleupnp-v.exe .

linux:
	v -d ui2_custom_rendering -o bubbleupnp-v .

macos:
	v -d ui2_custom_rendering -o bubbleupnp-v .

native-macos:
	v -o bubbleupnp-v .

# The Android and iOS backends live in ui2 itself. These targets need the
# platform SDK/NDK installed; they are kept explicit rather than pretending a
# desktop C binary is a mobile package.
android:
	v -os android -arch arm64 -cc "$(ANDROID_CC)" -d ui2_custom_rendering -o bubbleupnp-v-android-arm64 .

ios:
	v -os ios -arch arm64 -o bubbleupnp-v-ios .

test:
	v test .

fmt:
	v fmt -w .

check:
	v -check .

run:
	v -d ui2_custom_rendering run .

clean:
	rm -f bubbleupnp-v bubbleupnp-v.exe bubbleupnp-v-android-arm64 bubbleupnp-v-linux-amd64 bubbleupnp-v-windows-amd64.exe bubbleupnp-v-ios

# Toolchain for tool/dev.sh. The Flutter version also appears in .github/workflows/ci.yml.
FROM ghcr.io/cirruslabs/flutter:3.44.0@sha256:46691e311715845de03a3ba4753a475476936805b29431b1f00f1816981033f8

# The Android build and its plugins need these; without them every fresh container downloads them again.
RUN yes | sdkmanager --licenses > /dev/null \
    && sdkmanager "platforms;android-35" "ndk;28.2.13676358" "cmake;3.22.1" > /dev/null

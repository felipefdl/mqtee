#!/bin/bash
set -e

# MACOS_ONLY=1  Build only the macOS arm64 slice (for CI / CodeQL). Skips iOS
#               targets, x86_64 lipo, and license generation.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
RUST_DIR="$SCRIPT_DIR"
# MQTeeCore is a local Swift package: Package.swift and the generated bindings are committed,
# the XCFramework is build output.
OUTPUT_DIR="$PROJECT_DIR/MQTeeCore"
XCFRAMEWORK_DIR="$OUTPUT_DIR/mqtee_core.xcframework"
BINDINGS_DIR="$OUTPUT_DIR/Sources/MQTeeCore"
GENERATED_DIR="$OUTPUT_DIR/generated"
MACOS_ONLY="${MACOS_ONLY:-0}"

echo "=== MQTee Core Rust Library Builder ==="
if [ "$MACOS_ONLY" = "1" ]; then
    echo "Mode: MACOS_ONLY (arm64 darwin, for CI/CodeQL)"
fi
echo ""

# Check for Rust installation
if ! command -v cargo &> /dev/null; then
    echo "Error: Rust is not installed."
    echo ""
    echo "Please install Rust using:"
    echo "  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"
    echo ""
    echo "After installation, restart your terminal and run this script again."
    exit 1
fi

echo "Rust version: $(rustc --version)"
echo "Cargo version: $(cargo --version)"
echo ""

cd "$RUST_DIR"

# Match the app's deployment targets. Without these, rustc and cc (aws-lc-sys C code) target the
# installed SDK's OS version, so the linked objects can require a newer OS than the app supports.
export MACOSX_DEPLOYMENT_TARGET=26.0
export IPHONEOS_DEPLOYMENT_TARGET=26.0

# Ensure build targets are installed
echo "Ensuring build targets are installed..."
rustup target add aarch64-apple-darwin 2>/dev/null || true
if [ "$MACOS_ONLY" != "1" ]; then
    rustup target add x86_64-apple-darwin 2>/dev/null || true
    rustup target add aarch64-apple-ios 2>/dev/null || true
    rustup target add aarch64-apple-ios-sim 2>/dev/null || true
    rustup target add x86_64-apple-ios 2>/dev/null || true
fi

# uniffi-bindgen is built from local binary target (uniffi-bindgen.rs)

# Build for macOS arm64 (always)
echo ""
echo "Building for macOS arm64..."
cargo build --release --target aarch64-apple-darwin

if [ "$MACOS_ONLY" != "1" ]; then
    echo ""
    echo "Building for macOS x86_64..."
    cargo build --release --target x86_64-apple-darwin

    echo ""
    echo "Building for iOS arm64..."
    cargo build --release --target aarch64-apple-ios

    echo ""
    echo "Building for iOS Simulator arm64..."
    cargo build --release --target aarch64-apple-ios-sim

    echo ""
    echo "Building for iOS Simulator x86_64..."
    cargo build --release --target x86_64-apple-ios
fi

# Create output directories
mkdir -p "$BINDINGS_DIR"
mkdir -p "$OUTPUT_DIR/Headers"

# Create macOS library (universal or arm64-only)
echo ""
echo "Creating macOS library..."
MACOS_LIB_DIR="$OUTPUT_DIR/lib-macos"
mkdir -p "$MACOS_LIB_DIR"
if [ "$MACOS_ONLY" = "1" ]; then
    cp target/aarch64-apple-darwin/release/libmqtee_core.a "$MACOS_LIB_DIR/libmqtee_core.a"
else
    lipo -create \
        target/aarch64-apple-darwin/release/libmqtee_core.a \
        target/x86_64-apple-darwin/release/libmqtee_core.a \
        -output "$MACOS_LIB_DIR/libmqtee_core.a"
fi

if [ "$MACOS_ONLY" != "1" ]; then
    echo "Creating iOS Simulator universal binary..."
    IOS_SIM_LIB_DIR="$OUTPUT_DIR/lib-ios-sim"
    mkdir -p "$IOS_SIM_LIB_DIR"
    lipo -create \
        target/aarch64-apple-ios-sim/release/libmqtee_core.a \
        target/x86_64-apple-ios/release/libmqtee_core.a \
        -output "$IOS_SIM_LIB_DIR/libmqtee_core.a"

    IOS_DEVICE_LIB="target/aarch64-apple-ios/release/libmqtee_core.a"
fi

# Generate Swift bindings using uniffi-bindgen
echo ""
echo "Generating Swift bindings..."
rm -rf "$GENERATED_DIR"
cargo run --bin uniffi-bindgen generate \
    target/aarch64-apple-darwin/release/libmqtee_core.a \
    --language swift \
    --out-dir "$GENERATED_DIR"

# Swift bindings go to the package's MQTeeCore target; the FFI header goes into the XCFramework.
# uniffi's own modulemap is replaced by the one below.
mv "$GENERATED_DIR/mqtee_core.swift" "$BINDINGS_DIR/mqtee_core.swift"
mv "$GENERATED_DIR/mqtee_coreFFI.h" "$OUTPUT_DIR/Headers/"
rm -rf "$GENERATED_DIR"

# Create module map
cat > "$OUTPUT_DIR/Headers/module.modulemap" << 'EOF'
module mqtee_coreFFI {
    header "mqtee_coreFFI.h"
    export *
}
EOF

# Build XCFramework
echo ""
echo "Creating XCFramework..."
rm -rf "$XCFRAMEWORK_DIR"
if [ "$MACOS_ONLY" = "1" ]; then
    xcodebuild -create-xcframework \
        -library "$MACOS_LIB_DIR/libmqtee_core.a" \
        -headers "$OUTPUT_DIR/Headers" \
        -output "$XCFRAMEWORK_DIR"
else
    xcodebuild -create-xcframework \
        -library "$MACOS_LIB_DIR/libmqtee_core.a" \
        -headers "$OUTPUT_DIR/Headers" \
        -library "$IOS_DEVICE_LIB" \
        -headers "$OUTPUT_DIR/Headers" \
        -library "$IOS_SIM_LIB_DIR/libmqtee_core.a" \
        -headers "$OUTPUT_DIR/Headers" \
        -output "$XCFRAMEWORK_DIR"
fi

# Clean up temporary directories (headers are now inside the xcframework)
rm -rf "$MACOS_LIB_DIR" "${IOS_SIM_LIB_DIR:-}" "$OUTPUT_DIR/Headers"

# Generate license bundle for App Store attribution (skip in MACOS_ONLY CI builds)
if [ "$MACOS_ONLY" != "1" ]; then
    echo ""
    echo "Generating license bundle..."
    mkdir -p "$PROJECT_DIR/mqtee/Resources"
    if command -v cargo-bundle-licenses &> /dev/null || cargo bundle-licenses --help &> /dev/null; then
        "$SCRIPT_DIR/generate-licenses.sh"
    else
        echo "Warning: cargo-bundle-licenses not installed; skipping license bundle."
    fi
fi

echo ""
echo "=== Build Complete ==="
echo ""
echo "Output files:"
echo "  XCFramework:   $XCFRAMEWORK_DIR"
echo "  Swift sources: $BINDINGS_DIR/mqtee_core.swift"
echo ""
echo "XCFramework contents:"
ls -la "$XCFRAMEWORK_DIR/"

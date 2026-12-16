#!/usr/bin/env bash
set -euo pipefail

# Build the minimal static OpenCV packages used by wechat_qrcode.
# Output layout follows the common Lycium/QuickJS convention:
#   wechat_qrcode/libs/<abi>/include/opencv4
#   wechat_qrcode/libs/<abi>/lib/libopencv_*.a
#   wechat_qrcode/libs/<abi>/lib/cmake/opencv4/OpenCVConfig.cmake

OPENCV_VERSION=4.8.0
EXPECTED_SHA512=cb28d8564ef6c1a4cd513506b57280ccbb51b483d7c1497d62ba4b97b05a19a6a8fee58a2f917835359d9029a4ac0a99fcb6392265f9bfe555d356c7bd0ad7eb
DEFAULT_ABIS="arm64-v8a x86_64"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_ROOT="$ROOT/.build/opencv"
ARCHIVE="$BUILD_ROOT/$OPENCV_VERSION.zip"
SRC_DIR="$BUILD_ROOT/opencv-$OPENCV_VERSION"
LIBS_ROOT="$ROOT/wechat_qrcode/libs"

if [[ -z "${OHOS_SDK:-}" ]]; then
  if [[ -d "/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony" ]]; then
    OHOS_SDK="/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony"
  elif [[ -d "$HOME/ohos/command-line-tools/sdk/default/openharmony" ]]; then
    OHOS_SDK="$HOME/ohos/command-line-tools/sdk/default/openharmony"
  else
    echo "ERROR: set OHOS_SDK to the HarmonyOS SDK directory containing native/." >&2
    exit 1
  fi
fi

OHOS_SDK_NATIVE="$OHOS_SDK/native"
CMAKE="$OHOS_SDK_NATIVE/build-tools/cmake/bin/cmake"
NINJA="$OHOS_SDK_NATIVE/build-tools/cmake/bin/ninja"
TOOLCHAIN="$OHOS_SDK_NATIVE/build/cmake/ohos.toolchain.cmake"

if [[ -n "${ABI:-}" ]]; then
  ABI_LIST=("$ABI")
else
  read -r -a ABI_LIST <<< "${ABIS:-$DEFAULT_ABIS}"
fi

for abi in "${ABI_LIST[@]}"; do
  if [[ "$abi" != "arm64-v8a" && "$abi" != "x86_64" ]]; then
    echo "ERROR: unsupported ABI '$abi'. Use arm64-v8a or x86_64." >&2
    exit 1
  fi
done

opencv_config_for_abi() {
  echo "$LIBS_ROOT/$1/lib/cmake/opencv4/OpenCVConfig.cmake"
}

mkdir -p "$BUILD_ROOT"

if [[ ! -f "$ARCHIVE" ]]; then
  echo "Downloading OpenCV $OPENCV_VERSION (resumable)..."
  for attempt in 1 2 3 4 5 6 7 8; do
    if curl -fL --http1.1 -C - --connect-timeout 20 \
      --retry 5 --retry-all-errors --retry-delay 2 \
      "https://gitee.com/lycium_pkg_mirror/opencv/repository/archive/$OPENCV_VERSION.zip" \
      -o "$ARCHIVE.tmp"; then
      mv "$ARCHIVE.tmp" "$ARCHIVE"
      break
    fi
    echo "Download interrupted (attempt $attempt); resuming..." >&2
    sleep 2
  done
  if [[ ! -f "$ARCHIVE" ]]; then
    echo "ERROR: failed to download OpenCV archive." >&2
    exit 1
  fi
fi

ACTUAL_SHA512="$(shasum -a 512 "$ARCHIVE" | cut -d ' ' -f 1)"
if [[ "$ACTUAL_SHA512" != "$EXPECTED_SHA512" ]]; then
  echo "ERROR: OpenCV archive checksum mismatch." >&2
  echo "Expected: $EXPECTED_SHA512" >&2
  echo "Actual:   $ACTUAL_SHA512" >&2
  exit 1
fi

echo "Cleaning previous OpenCV source and build outputs..."
rm -rf "$SRC_DIR"
for abi in "${ABI_LIST[@]}"; do
  rm -rf "$BUILD_ROOT/build-$abi" "$LIBS_ROOT/$abi"
done

echo "Extracting OpenCV..."
unzip -q "$ARCHIVE" -d "$BUILD_ROOT"
if [[ ! -f "$SRC_DIR/CMakeLists.txt" ]]; then
  echo "ERROR: archive does not contain $SRC_DIR/CMakeLists.txt" >&2
  exit 1
fi

build_abi() {
  local abi="$1"
  local build_dir="$BUILD_ROOT/build-$abi"
  local install_dir="$LIBS_ROOT/$abi"
  local config_file
  config_file="$(opencv_config_for_abi "$abi")"

  mkdir -p "$install_dir"

  local -a arch_args=("-DOHOS_ARCH=$abi")
  if [[ "$abi" == "arm64-v8a" ]]; then
    arch_args+=("-DENABLE_NEON=OFF")
  fi

  echo "===== Building OpenCV for $abi ====="
  "$CMAKE" -G Ninja \
    -S "$SRC_DIR" \
    -B "$build_dir" \
    -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
    -DCMAKE_MAKE_PROGRAM="$NINJA" \
    -DOHOS_SDK_NATIVE="$OHOS_SDK_NATIVE" \
    "${arch_args[@]}" \
    -DOHOS_STL=c++_shared \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$install_dir" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_LIST=core,imgproc,dnn \
    -DBUILD_TESTS=OFF \
    -DBUILD_PERF_TESTS=OFF \
    -DBUILD_EXAMPLES=OFF \
    -DBUILD_DOCS=OFF \
    -DBUILD_opencv_apps=OFF \
    -DBUILD_opencv_java=OFF \
    -DBUILD_opencv_python2=OFF \
    -DBUILD_opencv_python3=OFF \
    -DBUILD_PROTOBUF=ON \
    -DWITH_PROTOBUF=ON \
    -Dprotobuf_BUILD_TESTS=OFF \
    -DWITH_OPENCL=OFF \
    -DOPENCV_DNN_OPENCL=OFF \
    -DWITH_CUDA=OFF \
    -DWITH_IPP=OFF \
    -DWITH_ITT=OFF \
    -DWITH_TBB=OFF \
    -DWITH_OPENMP=OFF \
    -DWITH_FFMPEG=OFF \
    -DWITH_GSTREAMER=OFF \
    -DWITH_GTK=OFF \
    -DWITH_QT=OFF \
    -DWITH_V4L=OFF \
    -DWITH_1394=OFF \
    -DWITH_JPEG=OFF \
    -DWITH_PNG=OFF \
    -DWITH_TIFF=OFF \
    -DWITH_WEBP=OFF \
    -DWITH_OPENJPEG=OFF \
    -DWITH_JASPER=OFF \
    -DWITH_OPENEXR=OFF \
    -DWITH_IMGCODEC_HDR=OFF \
    -DWITH_IMGCODEC_SUNRASTER=OFF \
    -DWITH_IMGCODEC_PXM=OFF \
    -DWITH_IMGCODEC_PFM=OFF \
    -DWITH_ADE=OFF \
    -DWITH_QUIRC=OFF

  echo "Building OpenCV for $abi..."
  "$CMAKE" --build "$build_dir" --parallel "${JOBS:-8}"

  echo "Installing OpenCV for $abi to $install_dir..."
  "$CMAKE" --install "$build_dir"

  if [[ ! -f "$config_file" ]]; then
    config_file="$(find "$install_dir" "$build_dir" -name OpenCVConfig.cmake -type f -print -quit)"
  fi
  if [[ -z "$config_file" || ! -f "$config_file" ]]; then
    echo "ERROR: OpenCVConfig.cmake was not found after installation for $abi." >&2
    exit 1
  fi

  echo "OpenCV ready for $abi: $config_file"
}

for abi in "${ABI_LIST[@]}"; do
  build_abi "$abi"
done

echo "OpenCV outputs:"
for abi in "${ABI_LIST[@]}"; do
  echo "  $abi: $LIBS_ROOT/$abi"
done

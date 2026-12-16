#include "core/image_converter.h"

#include <limits>

#include "opencv2/imgproc.hpp"

namespace ohos_wechat_qrcode {

int bytesPerPixel(PixelFormat format) {
    switch (format) {
        case PixelFormat::GRAY_8:
            return 1;
        case PixelFormat::RGB_888:
            return 3;
        case PixelFormat::RGBA_8888:
        case PixelFormat::BGRA_8888:
            return 4;
    }
    return 0;
}

PixelFormat parsePixelFormat(const std::string& value) {
    if (value == "GRAY_8") return PixelFormat::GRAY_8;
    if (value == "RGB_888") return PixelFormat::RGB_888;
    if (value == "RGBA_8888") return PixelFormat::RGBA_8888;
    if (value == "BGRA_8888") return PixelFormat::BGRA_8888;
    throw QrError(ERR_UNSUPPORTED_FORMAT, "Unsupported pixel format: " + value);
}

namespace {

bool checkedRowBytes(int width, int channels, size_t& rowBytes) {
    if (width <= 0 || channels <= 0 || width > std::numeric_limits<int>::max() / channels) {
        return false;
    }
    rowBytes = static_cast<size_t>(width) * static_cast<size_t>(channels);
    return true;
}

Rect validateCrop(const Rect* crop, int imageWidth, int imageHeight) {
    Rect rect;
    if (crop == nullptr) {
        rect = {0, 0, imageWidth, imageHeight};
    } else {
        rect = *crop;
        if (rect.x < 0 || rect.y < 0 || rect.width <= 0 || rect.height <= 0 ||
            rect.x > imageWidth || rect.y > imageHeight ||
            rect.width > imageWidth - rect.x || rect.height > imageHeight - rect.y) {
            throw QrError(ERR_INVALID_ARGUMENT, "Crop rectangle is outside the source image");
        }
    }
    return rect;
}

}  // namespace

cv::Mat toGray(const Frame& frame, const Rect* crop) {
    if (frame.data == nullptr || frame.length == 0 || frame.width <= 0 || frame.height <= 0) {
        throw QrError(ERR_INVALID_ARGUMENT, "Frame data, width and height are required");
    }

    const int channels = bytesPerPixel(frame.format);
    if (channels == 0) {
        throw QrError(ERR_UNSUPPORTED_FORMAT, "Unsupported pixel format");
    }

    size_t packedRowBytes = 0;
    if (!checkedRowBytes(frame.width, channels, packedRowBytes)) {
        throw QrError(ERR_INVALID_ARGUMENT, "Image width is too large");
    }
    const size_t rowBytes = frame.stride > 0 ? static_cast<size_t>(frame.stride) : packedRowBytes;
    if (rowBytes < packedRowBytes) {
        throw QrError(ERR_INVALID_ARGUMENT, "stride is smaller than a packed row");
    }
    const size_t rowCount = static_cast<size_t>(frame.height - 1);
    if (rowCount > 0 &&
        rowBytes > std::numeric_limits<size_t>::max() / rowCount) {
        throw QrError(ERR_INVALID_ARGUMENT, "Frame size overflow");
    }
    const size_t rowOffset = rowBytes * rowCount;
    if (packedRowBytes > std::numeric_limits<size_t>::max() - rowOffset) {
        throw QrError(ERR_INVALID_ARGUMENT, "Frame size overflow");
    }
    const size_t required = rowOffset + packedRowBytes;
    if (frame.length < required) {
        throw QrError(ERR_INVALID_ARGUMENT,
                      "ArrayBuffer is smaller than width, height and stride require");
    }

    const Rect rect = validateCrop(crop, frame.width, frame.height);
    // OpenCV only wraps the caller's buffer here. The color conversion or clone below owns
    // the returned pixels, so the NAPI input copy may be released after this function returns.
    cv::Mat source(frame.height, frame.width, CV_MAKETYPE(CV_8U, channels),
                   const_cast<uint8_t*>(frame.data), rowBytes);
    cv::Mat roi = source(cv::Rect(rect.x, rect.y, rect.width, rect.height));
    cv::Mat gray;

    switch (frame.format) {
        case PixelFormat::GRAY_8:
            gray = roi.clone();
            break;
        case PixelFormat::RGB_888:
            cv::cvtColor(roi, gray, cv::COLOR_RGB2GRAY);
            break;
        case PixelFormat::RGBA_8888:
            cv::cvtColor(roi, gray, cv::COLOR_RGBA2GRAY);
            break;
        case PixelFormat::BGRA_8888:
            cv::cvtColor(roi, gray, cv::COLOR_BGRA2GRAY);
            break;
    }

    if (gray.empty() || gray.type() != CV_8UC1 || !gray.isContinuous()) {
        throw QrError(ERR_DECODE, "Failed to create a continuous grayscale image");
    }
    return gray;
}

}  // namespace ohos_wechat_qrcode

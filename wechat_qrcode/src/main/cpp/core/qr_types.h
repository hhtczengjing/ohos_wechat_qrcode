#ifndef SCANKIT_QR_TYPES_H
#define SCANKIT_QR_TYPES_H

#include <cstddef>
#include <cstdint>
#include <stdexcept>
#include <string>
#include <vector>

namespace ohos_wechat_qrcode {

constexpr int ERR_INVALID_ARGUMENT = 10001;
constexpr int ERR_NOT_INITIALIZED = 10002;
constexpr int ERR_INIT_MODEL = 10003;
constexpr int ERR_UNSUPPORTED_FORMAT = 10004;
constexpr int ERR_PIXEL_MAP_READ = 10005;
constexpr int ERR_DECODE = 10006;

enum class PixelFormat {
    GRAY_8,
    RGB_888,
    RGBA_8888,
    BGRA_8888,
};

struct Rect {
    int x = 0;
    int y = 0;
    int width = 0;
    int height = 0;
};

struct Frame {
    const uint8_t* data = nullptr;
    size_t length = 0;
    int width = 0;
    int height = 0;
    int stride = 0;
    PixelFormat format = PixelFormat::RGBA_8888;
};

struct Point {
    float x = 0.f;
    float y = 0.f;
};

struct QrResult {
    std::string text;
    std::vector<Point> points;
};

class QrError : public std::runtime_error {
public:
    QrError(int code, const std::string& message) : std::runtime_error(message), code_(code) {}

    int code() const { return code_; }

private:
    int code_;
};

int bytesPerPixel(PixelFormat format);
PixelFormat parsePixelFormat(const std::string& value);

}  // namespace ohos_wechat_qrcode

#endif

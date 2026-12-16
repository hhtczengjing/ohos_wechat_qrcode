#ifndef SCANKIT_IMAGE_CONVERTER_H
#define SCANKIT_IMAGE_CONVERTER_H

#include "core/qr_types.h"
#include "opencv2/core.hpp"

namespace ohos_wechat_qrcode {

// Validates the frame, applies an optional crop, and returns a tightly packed CV_8UC1 image.
cv::Mat toGray(const Frame& frame, const Rect* crop);

}  // namespace ohos_wechat_qrcode

#endif

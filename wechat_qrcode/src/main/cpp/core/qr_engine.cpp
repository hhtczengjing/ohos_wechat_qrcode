#include "core/qr_engine.h"

#include <cmath>
#include <utility>

#include "core/image_converter.h"

namespace ohos_wechat_qrcode {
namespace {

std::vector<Point> extractCorners(const cv::Mat& corners, float offsetX, float offsetY) {
    if (corners.empty()) {
        return {};
    }

    cv::Mat floatCorners;
    if (corners.type() == CV_32F) {
        floatCorners = corners;
    } else {
        corners.convertTo(floatCorners, CV_32F);
    }
    if (!floatCorners.isContinuous()) {
        floatCorners = floatCorners.clone();
    }
    floatCorners = floatCorners.reshape(1, 1);
    if (floatCorners.cols < 8) {
        return {};
    }

    const float* values = floatCorners.ptr<float>(0);
    std::vector<Point> points;
    points.reserve(4);
    for (int i = 0; i < 4; ++i) {
        points.push_back({values[i * 2] + offsetX, values[i * 2 + 1] + offsetY});
    }
    return points;
}

}  // namespace

QrEngine& QrEngine::instance() {
    static QrEngine engine;
    return engine;
}

void QrEngine::init(const std::string& detectorProto,
                    const std::string& detectorModel,
                    const std::string& srProto,
                    const std::string& srModel) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (ready_) {
        return;
    }

    try {
        auto detector = cv::makePtr<cv::wechat_qrcode::WeChatQRCode>(
            detectorProto, detectorModel, srProto, srModel);
        detector_ = std::move(detector);
        ready_ = true;
    } catch (const cv::Exception& error) {
        detector_.release();
        ready_ = false;
        throw QrError(ERR_INIT_MODEL, error.what());
    } catch (const std::exception& error) {
        detector_.release();
        ready_ = false;
        throw QrError(ERR_INIT_MODEL, error.what());
    }
}

bool QrEngine::isReady() const {
    return ready_.load();
}

std::vector<QrResult> QrEngine::detect(
    const Frame& frame,
    const Rect* crop,
    float scaleFactor,
    std::vector<std::vector<Point>>* candidates) {
    if (!std::isfinite(scaleFactor) ||
        (scaleFactor != -1.f && !(scaleFactor > 0.f && scaleFactor <= 1.f))) {
        throw QrError(ERR_INVALID_ARGUMENT, "scaleFactor must be -1 or in (0, 1]");
    }
    if (!ready_) {
        throw QrError(ERR_NOT_INITIALIZED, "WeChatQRKit.init() has not completed");
    }

    cv::Mat gray = toGray(frame, crop);
    const float offsetX = crop == nullptr ? 0.f : static_cast<float>(crop->x);
    const float offsetY = crop == nullptr ? 0.f : static_cast<float>(crop->y);

    std::lock_guard<std::mutex> lock(mutex_);
    if (!detector_) {
        throw QrError(ERR_NOT_INITIALIZED, "QR detector is not available");
    }

    try {
        if (candidates != nullptr) {
            candidates->clear();
        }
        detector_->setScaleFactor(scaleFactor);
        std::vector<cv::Mat> cornerMats;
        const std::vector<std::string> texts = detector_->detectAndDecode(gray, cornerMats);

        std::vector<QrResult> results;
        results.reserve(texts.size());
        for (size_t i = 0; i < texts.size(); ++i) {
            QrResult result;
            result.text = texts[i];
            if (i < cornerMats.size()) {
                result.points = extractCorners(cornerMats[i], offsetX, offsetY);
            }
            results.push_back(std::move(result));
        }

        // When every decode fails, the second detectAndDecode output still contains
        // raw detector proposals. Expose them for camera auto-zoom without treating
        // them as decoded QR results.
        if (candidates != nullptr && texts.empty()) {
            candidates->reserve(cornerMats.size());
            for (const cv::Mat& cornerMat : cornerMats) {
                std::vector<Point> points = extractCorners(cornerMat, offsetX, offsetY);
                if (points.size() == 4) {
                    candidates->push_back(std::move(points));
                }
            }
        }
        return results;
    } catch (const cv::Exception& error) {
        throw QrError(ERR_DECODE, error.what());
    } catch (const std::exception& error) {
        throw QrError(ERR_DECODE, error.what());
    }
}

}  // namespace ohos_wechat_qrcode

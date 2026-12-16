#ifndef SCANKIT_QR_ENGINE_H
#define SCANKIT_QR_ENGINE_H

#include <atomic>
#include <mutex>
#include <string>
#include <vector>

#include "core/qr_types.h"
#include "opencv2/core.hpp"
#include "wechat_qrcode.hpp"

namespace ohos_wechat_qrcode {

class QrEngine {
public:
    static QrEngine& instance();

    void init(const std::string& detectorProto,
              const std::string& detectorModel,
              const std::string& srProto,
              const std::string& srModel);

    bool isReady() const;

    std::vector<QrResult> detect(
        const Frame& frame,
        const Rect* crop,
        float scaleFactor,
        std::vector<std::vector<Point>>* candidates = nullptr);

private:
    QrEngine() = default;
    QrEngine(const QrEngine&) = delete;
    QrEngine& operator=(const QrEngine&) = delete;

    std::mutex mutex_;
    std::atomic<bool> ready_{false};
    cv::Ptr<cv::wechat_qrcode::WeChatQRCode> detector_;
};

}  // namespace ohos_wechat_qrcode

#endif

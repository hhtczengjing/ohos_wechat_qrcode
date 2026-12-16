#include <fstream>
#include <iostream>
#include <iterator>
#include <string>
#include <vector>

#include "core/qr_engine.h"

int main(int argc, char** argv) {
    if (argc < 5 || argc > 7) {
        std::cerr << "Usage: qr_smoke <model_dir> <raw> <width> <height> "
                     "[GRAY_8|RGB_888|RGBA_8888|BGRA_8888] [stride]\n";
        return 1;
    }

    const std::string modelDir = argv[1];
    const std::string rawPath = argv[2];
    const int width = std::stoi(argv[3]);
    const int height = std::stoi(argv[4]);

    std::ifstream input(rawPath, std::ios::binary);
    if (!input) {
        std::cerr << "Unable to read " << rawPath << "\n";
        return 1;
    }
    std::vector<uint8_t> bytes((std::istreambuf_iterator<char>(input)),
                               std::istreambuf_iterator<char>());

    try {
        auto& engine = ohos_wechat_qrcode::QrEngine::instance();
        engine.init(modelDir + "/detect.prototxt", modelDir + "/detect.caffemodel",
                    modelDir + "/sr.prototxt", modelDir + "/sr.caffemodel");
        std::cout << "READY\n";

        ohos_wechat_qrcode::Frame frame;
        frame.data = bytes.data();
        frame.length = bytes.size();
        frame.width = width;
        frame.height = height;
        frame.format = argc >= 6 ? ohos_wechat_qrcode::parsePixelFormat(argv[5])
                                 : ohos_wechat_qrcode::PixelFormat::GRAY_8;
        frame.stride = argc >= 7 ? std::stoi(argv[6])
                                 : width * ohos_wechat_qrcode::bytesPerPixel(frame.format);

        const auto results = engine.detect(frame, nullptr, -1.f);
        std::cout << "COUNT:" << results.size() << "\n";
        for (size_t i = 0; i < results.size(); ++i) {
            std::cout << "TEXT[" << i << "]:" << results[i].text << "\n";
            std::cout << "POINTS[" << i << "]:";
            for (const auto& point : results[i].points) {
                std::cout << " " << point.x << "," << point.y;
            }
            std::cout << "\n";
        }
        return results.empty() ? 3 : 0;
    } catch (const ohos_wechat_qrcode::QrError& error) {
        std::cerr << "QR_ERROR:" << error.code() << ":" << error.what() << "\n";
        return 2;
    } catch (const std::exception& error) {
        std::cerr << "ERROR:" << error.what() << "\n";
        return 2;
    } catch (...) {
        std::cerr << "UNKNOWN_ERROR\n";
        return 2;
    }
}

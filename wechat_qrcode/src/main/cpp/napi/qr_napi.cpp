#include <cstring>
#include <memory>
#include <string>
#include <vector>

#include "napi/native_api.h"
#include "core/qr_engine.h"

using ohos_wechat_qrcode::Frame;
using ohos_wechat_qrcode::Point;
using ohos_wechat_qrcode::PixelFormat;
using ohos_wechat_qrcode::QrError;
using ohos_wechat_qrcode::QrResult;
using ohos_wechat_qrcode::Rect;

namespace {

constexpr int ERR_INVALID_ARGUMENT = ohos_wechat_qrcode::ERR_INVALID_ARGUMENT;
constexpr int ERR_INIT_MODEL = ohos_wechat_qrcode::ERR_INIT_MODEL;
constexpr int ERR_DECODE = ohos_wechat_qrcode::ERR_DECODE;

void ThrowError(napi_env env, int code, const std::string& message) {
    napi_value error;
    napi_value codeValue;
    napi_value messageValue;
    napi_create_string_utf8(env, message.c_str(), message.size(), &messageValue);
    napi_create_error(env, nullptr, messageValue, &error);
    napi_create_int32(env, code, &codeValue);
    napi_set_named_property(env, error, "code", codeValue);
    napi_throw(env, error);
}

napi_value GetProperty(napi_env env, napi_value object, const char* name) {
    napi_value value;
    if (napi_get_named_property(env, object, name, &value) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, std::string("Missing property: ") + name);
    }
    return value;
}

int32_t GetInt32(napi_env env, napi_value object, const char* name) {
    int32_t value = 0;
    if (napi_get_value_int32(env, GetProperty(env, object, name), &value) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, std::string("Invalid integer property: ") + name);
    }
    return value;
}

double GetDouble(napi_env env, napi_value object, const char* name) {
    double value = 0;
    if (napi_get_value_double(env, GetProperty(env, object, name), &value) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, std::string("Invalid number property: ") + name);
    }
    return value;
}

bool GetBool(napi_env env, napi_value object, const char* name) {
    bool value = false;
    if (napi_get_value_bool(env, GetProperty(env, object, name), &value) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, std::string("Invalid boolean property: ") + name);
    }
    return value;
}

std::string GetString(napi_env env, napi_value value) {
    size_t length = 0;
    if (napi_get_value_string_utf8(env, value, nullptr, 0, &length) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, "Expected a string");
    }
    std::string result(length + 1, '\0');
    size_t copied = 0;
    if (napi_get_value_string_utf8(env, value, result.data(), result.size(), &copied) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, "Failed to read string");
    }
    result.resize(copied);
    return result;
}

std::vector<uint8_t> GetArrayBufferCopy(napi_env env, napi_value value) {
    void* data = nullptr;
    size_t length = 0;
    if (napi_get_arraybuffer_info(env, value, &data, &length) != napi_ok) {
        throw QrError(ERR_INVALID_ARGUMENT, "data must be an ArrayBuffer");
    }
    if (length == 0) {
        return {};
    }
    const auto* begin = static_cast<const uint8_t*>(data);
    return std::vector<uint8_t>(begin, begin + length);
}

std::string Utf8Lossy(const std::string& input) {
    std::string output;
    output.reserve(input.size());
    const auto* bytes = reinterpret_cast<const uint8_t*>(input.data());
    size_t i = 0;
    while (i < input.size()) {
        const uint8_t first = bytes[i];
        size_t length = 0;
        uint32_t codePoint = 0;
        if (first < 0x80) {
            output.push_back(static_cast<char>(first));
            ++i;
            continue;
        } else if (first >= 0xC2 && first <= 0xDF) {
            length = 2;
            codePoint = first & 0x1F;
        } else if (first >= 0xE0 && first <= 0xEF) {
            length = 3;
            codePoint = first & 0x0F;
        } else if (first >= 0xF0 && first <= 0xF4) {
            length = 4;
            codePoint = first & 0x07;
        } else {
            output.append("\xEF\xBF\xBD");
            ++i;
            continue;
        }

        bool valid = i + length <= input.size();
        for (size_t j = 1; valid && j < length; ++j) {
            if ((bytes[i + j] & 0xC0) != 0x80) {
                valid = false;
            } else {
                codePoint = (codePoint << 6) | (bytes[i + j] & 0x3F);
            }
        }
        if (valid) {
            if ((length == 3 && codePoint < 0x800) ||
                (length == 4 && codePoint < 0x10000) ||
                (length == 3 && codePoint >= 0xD800 && codePoint <= 0xDFFF) ||
                codePoint > 0x10FFFF) {
                valid = false;
            }
        }
        if (!valid) {
            output.append("\xEF\xBF\xBD");
            ++i;
        } else {
            output.append(input, i, length);
            i += length;
        }
    }
    return output;
}

napi_value MakeError(napi_env env, int code, const std::string& message) {
    napi_value messageValue;
    napi_value error;
    napi_value codeValue;
    napi_create_string_utf8(env, message.c_str(), message.size(), &messageValue);
    napi_create_error(env, nullptr, messageValue, &error);
    napi_create_int32(env, code, &codeValue);
    napi_set_named_property(env, error, "code", codeValue);
    return error;
}

void Reject(napi_env env, napi_deferred deferred, int code, const std::string& message) {
    napi_reject_deferred(env, deferred, MakeError(env, code, message));
}

struct InitContext {
    napi_env env = nullptr;
    napi_deferred deferred = nullptr;
    napi_async_work work = nullptr;
    std::string detectorProto;
    std::string detectorModel;
    std::string srProto;
    std::string srModel;
    int errorCode = 0;
    std::string errorMessage;
};

void ExecuteInit(napi_env env, void* data) {
    auto* context = static_cast<InitContext*>(data);
    try {
        ohos_wechat_qrcode::QrEngine::instance().init(context->detectorProto, context->detectorModel, context->srProto, context->srModel);
    } catch (const QrError& error) {
        context->errorCode = error.code();
        context->errorMessage = error.what();
    } catch (const std::exception& error) {
        context->errorCode = ERR_INIT_MODEL;
        context->errorMessage = error.what();
    } catch (...) {
        context->errorCode = ERR_INIT_MODEL;
        context->errorMessage = "Unknown model initialization error";
    }
}

void CompleteInit(napi_env env, napi_status status, void* data) {
    std::unique_ptr<InitContext> context(static_cast<InitContext*>(data));
    if (context->errorCode != 0) {
        Reject(env, context->deferred, context->errorCode, context->errorMessage);
    } else {
        napi_value undefined;
        napi_get_undefined(env, &undefined);
        napi_resolve_deferred(env, context->deferred, undefined);
    }
    if (context->work != nullptr) {
        napi_delete_async_work(env, context->work);
    }
}

napi_value InitModels(napi_env env, napi_callback_info info) {
    size_t argc = 4;
    napi_value argv[4] = {nullptr};
    if (napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr) != napi_ok || argc < 4) {
        ThrowError(env, ERR_INVALID_ARGUMENT,
                   "initModels requires four model path arguments");
        return nullptr;
    }

    auto context = std::make_unique<InitContext>();
    try {
        context->detectorProto = GetString(env, argv[0]);
        context->detectorModel = GetString(env, argv[1]);
        context->srProto = GetString(env, argv[2]);
        context->srModel = GetString(env, argv[3]);
    } catch (const QrError& error) {
        ThrowError(env, error.code(), error.what());
        return nullptr;
    }

    napi_value promise;
    if (napi_create_promise(env, &context->deferred, &promise) != napi_ok) {
        return nullptr;
    }

    napi_value resourceName;
    napi_create_string_utf8(env, "WeChatQrInit", NAPI_AUTO_LENGTH, &resourceName);
    napi_status status = napi_create_async_work(
        env, nullptr, resourceName, ExecuteInit, CompleteInit, context.get(), &context->work);
    if (status != napi_ok) {
        Reject(env, context->deferred, ERR_INIT_MODEL, "Failed to create init work");
        return promise;
    }
    status = napi_queue_async_work(env, context->work);
    if (status != napi_ok) {
        Reject(env, context->deferred, ERR_INIT_MODEL, "Failed to queue init work");
        napi_delete_async_work(env, context->work);
        return promise;
    }
    context.release();
    return promise;
}

struct DetectContext {
    napi_env env = nullptr;
    napi_deferred deferred = nullptr;
    napi_async_work work = nullptr;
    std::vector<uint8_t> bytes;
    int width = 0;
    int height = 0;
    int stride = 0;
    PixelFormat format = PixelFormat::GRAY_8;
    bool hasCrop = false;
    Rect crop;
    float scaleFactor = -1.f;
    bool includeCandidates = false;
    std::vector<QrResult> results;
    std::vector<std::vector<Point>> candidates;
    int errorCode = 0;
    std::string errorMessage;
};

void ExecuteDetect(napi_env env, void* data) {
    auto* context = static_cast<DetectContext*>(data);
    try {
        Frame frame;
        frame.data = context->bytes.empty() ? nullptr : context->bytes.data();
        frame.length = context->bytes.size();
        frame.width = context->width;
        frame.height = context->height;
        frame.stride = context->stride;
        frame.format = context->format;
        context->results = ohos_wechat_qrcode::QrEngine::instance().detect(
            frame,
            context->hasCrop ? &context->crop : nullptr,
            context->scaleFactor,
            context->includeCandidates ? &context->candidates : nullptr);
    } catch (const QrError& error) {
        context->errorCode = error.code();
        context->errorMessage = error.what();
    } catch (const std::exception& error) {
        context->errorCode = ERR_DECODE;
        context->errorMessage = error.what();
    } catch (...) {
        context->errorCode = ERR_DECODE;
        context->errorMessage = "Unknown QR recognition error";
    }
}

napi_value MakePoint(napi_env env, float x, float y) {
    napi_value point;
    napi_value xValue;
    napi_value yValue;
    napi_create_object(env, &point);
    napi_create_double(env, x, &xValue);
    napi_create_double(env, y, &yValue);
    napi_set_named_property(env, point, "x", xValue);
    napi_set_named_property(env, point, "y", yValue);
    return point;
}

napi_value MakeResult(napi_env env, const QrResult& result) {
    napi_value object;
    napi_create_object(env, &object);

    const std::string text = Utf8Lossy(result.text);
    napi_value textValue;
    napi_create_string_utf8(env, text.data(), text.size(), &textValue);
    napi_set_named_property(env, object, "text", textValue);

    napi_value rawText;
    void* rawData = nullptr;
    napi_create_arraybuffer(env, result.text.size(), &rawData, &rawText);
    if (!result.text.empty()) {
        std::memcpy(rawData, result.text.data(), result.text.size());
    }
    napi_set_named_property(env, object, "rawText", rawText);

    napi_value points;
    napi_create_array_with_length(env, result.points.size(), &points);
    for (size_t i = 0; i < result.points.size(); ++i) {
        napi_value point = MakePoint(env, result.points[i].x, result.points[i].y);
        napi_set_element(env, points, i, point);
    }
    napi_set_named_property(env, object, "points", points);

    napi_value center;
    if (result.points.empty()) {
        napi_get_null(env, &center);
    } else {
        float centerX = 0.f;
        float centerY = 0.f;
        for (const auto& point : result.points) {
            centerX += point.x;
            centerY += point.y;
        }
        centerX /= static_cast<float>(result.points.size());
        centerY /= static_cast<float>(result.points.size());
        center = MakePoint(env, centerX, centerY);
    }
    napi_set_named_property(env, object, "center", center);
    return object;
}

napi_value MakeResultsArray(napi_env env, const std::vector<QrResult>& results) {
    napi_value array;
    napi_create_array_with_length(env, results.size(), &array);
    for (size_t i = 0; i < results.size(); ++i) {
        napi_set_element(env, array, i, MakeResult(env, results[i]));
    }
    return array;
}

napi_value MakeCandidatesArray(
    napi_env env,
    const std::vector<std::vector<Point>>& candidates) {
    napi_value array;
    napi_create_array_with_length(env, candidates.size(), &array);
    for (size_t i = 0; i < candidates.size(); ++i) {
        napi_value quad;
        napi_create_array_with_length(env, candidates[i].size(), &quad);
        for (size_t j = 0; j < candidates[i].size(); ++j) {
            napi_set_element(
                env, quad, j, MakePoint(env, candidates[i][j].x, candidates[i][j].y));
        }
        napi_set_element(env, array, i, quad);
    }
    return array;
}

void CompleteDetect(napi_env env, napi_status status, void* data) {
    std::unique_ptr<DetectContext> context(static_cast<DetectContext*>(data));
    if (context->errorCode != 0) {
        Reject(env, context->deferred, context->errorCode, context->errorMessage);
    } else if (!context->includeCandidates) {
        napi_resolve_deferred(env, context->deferred,
                              MakeResultsArray(env, context->results));
    } else {
        napi_value outcome;
        napi_create_object(env, &outcome);
        napi_set_named_property(env, outcome, "results",
                               MakeResultsArray(env, context->results));
        napi_set_named_property(env, outcome, "candidates",
                               MakeCandidatesArray(env, context->candidates));
        napi_resolve_deferred(env, context->deferred, outcome);
    }
    if (context->work != nullptr) {
        napi_delete_async_work(env, context->work);
    }
}

napi_value DetectInternal(napi_env env, napi_callback_info info, bool includeCandidates) {
    size_t argc = 1;
    napi_value argv[1] = {nullptr};
    if (napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr) != napi_ok || argc < 1) {
        ThrowError(env, ERR_INVALID_ARGUMENT, "detect requires an options object");
        return nullptr;
    }

    auto context = std::make_unique<DetectContext>();
    context->includeCandidates = includeCandidates;
    try {
        napi_value object = argv[0];
        context->bytes = GetArrayBufferCopy(env, GetProperty(env, object, "data"));
        context->width = GetInt32(env, object, "width");
        context->height = GetInt32(env, object, "height");
        context->stride = GetInt32(env, object, "stride");
        context->format = ohos_wechat_qrcode::parsePixelFormat(GetString(env, GetProperty(env, object, "format")));
        context->hasCrop = GetBool(env, object, "hasCrop");
        context->scaleFactor = static_cast<float>(GetDouble(env, object, "scaleFactor"));
        if (context->hasCrop) {
            context->crop.x = GetInt32(env, object, "cropX");
            context->crop.y = GetInt32(env, object, "cropY");
            context->crop.width = GetInt32(env, object, "cropWidth");
            context->crop.height = GetInt32(env, object, "cropHeight");
        }
    } catch (const QrError& error) {
        ThrowError(env, error.code(), error.what());
        return nullptr;
    }

    napi_value promise;
    if (napi_create_promise(env, &context->deferred, &promise) != napi_ok) {
        return nullptr;
    }

    napi_value resourceName;
    napi_create_string_utf8(env, "WeChatQrDetect", NAPI_AUTO_LENGTH, &resourceName);
    napi_status status = napi_create_async_work(
        env, nullptr, resourceName, ExecuteDetect, CompleteDetect, context.get(), &context->work);
    if (status != napi_ok) {
        Reject(env, context->deferred, ERR_DECODE, "Failed to create detect work");
        return promise;
    }
    status = napi_queue_async_work(env, context->work);
    if (status != napi_ok) {
        Reject(env, context->deferred, ERR_DECODE, "Failed to queue detect work");
        napi_delete_async_work(env, context->work);
        return promise;
    }
    context.release();
    return promise;
}

napi_value Detect(napi_env env, napi_callback_info info) {
    return DetectInternal(env, info, false);
}

napi_value DetectWithCandidates(napi_env env, napi_callback_info info) {
    return DetectInternal(env, info, true);
}

napi_value IsReady(napi_env env, napi_callback_info info) {
    napi_value value;
    napi_get_boolean(env, ohos_wechat_qrcode::QrEngine::instance().isReady(), &value);
    return value;
}

napi_value InitModule(napi_env env, napi_value exports) {
    napi_property_descriptor descriptors[] = {
        {"initModels", nullptr, InitModels, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"detect", nullptr, Detect, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"detectWithCandidates", nullptr, DetectWithCandidates, nullptr, nullptr, nullptr,
         napi_default, nullptr},
        {"isReady", nullptr, IsReady, nullptr, nullptr, nullptr, napi_default, nullptr},
    };
    napi_define_properties(env, exports, sizeof(descriptors) / sizeof(descriptors[0]), descriptors);
    return exports;
}

napi_module g_wechatQrcodeModule = {
    .nm_version = 1,
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = InitModule,
    .nm_modname = "wechat_qrcode",
    .nm_priv = nullptr,
    .reserved = {0},
};

extern "C" __attribute__((constructor)) void RegisterWechatQrcodeModule() {
    napi_module_register(&g_wechatQrcodeModule);
}

}  // namespace

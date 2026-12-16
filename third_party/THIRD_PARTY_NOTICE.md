# Third-party notices

This library contains or links to the following third-party components. Their copyright and license terms remain in force; this notice does not relicense those components.

## WeChat QRCode and embedded ZXing

- Source in `wechat_qrcode/src/main/cpp/third_party/wechat_qrcode/` is based on OpenCV 4.8.0's `wechat_qrcode` module, with local adaptations. Upstream: <https://github.com/opencv/opencv_contrib/tree/4.x/modules/wechat_qrcode>.
- Copyright (C) 2020 THL A29 Limited, a Tencent company.
- It contains ZXing-derived code: Copyright ZXing authors, licensed under the Apache License, Version 2.0.
- Preserve the copyright and license headers in every copied source file.

## OpenCV

- Version: 4.8.0.
- Project: <https://github.com/opencv/opencv>.
- License: Apache License 2.0.
- The build enables `core`, `imgproc`, and `dnn`, and statically links OpenCV's bundled protobuf and other enabled third-party dependencies. Full license texts for the exact built configuration are collected from the OpenCV source archive and its `3rdparty/` directories when preparing a binary release.

## WeChat QR Caffe models

Files:

- `detect.prototxt` / `detect.caffemodel`
- `sr.prototxt` / `sr.caffemodel`

Source: <https://github.com/WeChatCV/opencv_3rdparty>, pinned by OpenCV at commit `a8b69ccc738421293254aec5ddb38bd523503252`. The four bundled files match the MD5 hashes referenced by OpenCV 4.8.0 exactly. Redistribution terms for the models must be confirmed separately before a public/commercial release.

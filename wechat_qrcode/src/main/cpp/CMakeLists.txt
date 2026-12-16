cmake_minimum_required(VERSION 3.16)
project(wechat_qrcode)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(CURRENT_CPP_DIR ${CMAKE_CURRENT_SOURCE_DIR})
set(WECHAT_DIR ${CURRENT_CPP_DIR}/third_party/wechat_qrcode)
set(OPENCV_CONFIG_DIR "${CURRENT_CPP_DIR}/../../../libs/${OHOS_ARCH}/lib/cmake/opencv4")

if(NOT EXISTS "${OPENCV_CONFIG_DIR}/OpenCVConfig.cmake")
    message(FATAL_ERROR
        "OpenCV is not built for ${OHOS_ARCH}. Run ./scripts/build_opencv.sh first.")
endif()

set(OpenCV_DIR "${OPENCV_CONFIG_DIR}" CACHE PATH "OpenCV config directory" FORCE)

find_package(OpenCV 4.8.0 REQUIRED COMPONENTS core imgproc dnn)

file(GLOB_RECURSE WECHAT_SOURCES CONFIGURE_DEPENDS "${WECHAT_DIR}/*.cpp")
file(GLOB_RECURSE WECHAT_HEADERS CONFIGURE_DEPENDS "${WECHAT_DIR}/*.h" "${WECHAT_DIR}/*.hpp")

set(WECHAT_INCLUDE_DIRS "${WECHAT_DIR}")
foreach(HEADER ${WECHAT_HEADERS})
    get_filename_component(HEADER_DIR "${HEADER}" DIRECTORY)
    list(APPEND WECHAT_INCLUDE_DIRS "${HEADER_DIR}")
endforeach()
list(REMOVE_DUPLICATES WECHAT_INCLUDE_DIRS)

add_library(wechat_qrcode SHARED
    napi/qr_napi.cpp
    core/qr_engine.cpp
    core/image_converter.cpp
    ${WECHAT_SOURCES}
)

target_include_directories(wechat_qrcode PRIVATE
    ${CURRENT_CPP_DIR}
    ${WECHAT_INCLUDE_DIRS}
    ${OpenCV_INCLUDE_DIRS}
)

target_compile_options(wechat_qrcode PRIVATE
    -fexceptions
    -frtti
    -Wno-unused-parameter
)

target_compile_definitions(wechat_qrcode PRIVATE
    LOG_DOMAIN=0xD001
    LOG_TAG="WeChatQrcodeNative"
)

target_link_libraries(wechat_qrcode PRIVATE
    "-Wl,--start-group"
    ${OpenCV_LIBS}
    "-Wl,--end-group"
    libace_napi.z.so
    libhilog_ndk.z.so
)

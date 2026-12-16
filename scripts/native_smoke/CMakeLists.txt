cmake_minimum_required(VERSION 3.16)
project(qr_smoke)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(ROOT_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../..)
set(CPP_DIR ${ROOT_DIR}/wechat_qrcode/src/main/cpp)
set(WECHAT_DIR ${CPP_DIR}/third_party/wechat_qrcode)
if(OHOS_ARCH)
    set(OPENCV_CONFIG_DIR "${ROOT_DIR}/wechat_qrcode/libs/${OHOS_ARCH}/lib/cmake/opencv4")
    if(NOT EXISTS "${OPENCV_CONFIG_DIR}/OpenCVConfig.cmake")
        message(FATAL_ERROR "OpenCV is not built for ${OHOS_ARCH}. Run ./scripts/build_opencv.sh first.")
    endif()
    set(OpenCV_DIR "${OPENCV_CONFIG_DIR}" CACHE PATH "" FORCE)
endif()
find_package(OpenCV 4.8.0 REQUIRED COMPONENTS core imgproc dnn)

file(GLOB_RECURSE WECHAT_SOURCES CONFIGURE_DEPENDS "${WECHAT_DIR}/*.cpp")
file(GLOB_RECURSE WECHAT_HEADERS CONFIGURE_DEPENDS "${WECHAT_DIR}/*.h" "${WECHAT_DIR}/*.hpp")
set(WECHAT_INCLUDE_DIRS "${WECHAT_DIR}")
foreach(HEADER ${WECHAT_HEADERS})
    get_filename_component(HEADER_DIR "${HEADER}" DIRECTORY)
    list(APPEND WECHAT_INCLUDE_DIRS "${HEADER_DIR}")
endforeach()
list(REMOVE_DUPLICATES WECHAT_INCLUDE_DIRS)

add_executable(qr_smoke
    qr_smoke.cpp
    ${CPP_DIR}/core/qr_engine.cpp
    ${CPP_DIR}/core/image_converter.cpp
    ${WECHAT_SOURCES}
)
target_include_directories(qr_smoke PRIVATE
    ${CPP_DIR}
    ${WECHAT_INCLUDE_DIRS}
    ${OpenCV_INCLUDE_DIRS}
)
target_compile_options(qr_smoke PRIVATE -fexceptions -frtti -Wno-unused-parameter)
if(APPLE)
    target_link_libraries(qr_smoke PRIVATE ${OpenCV_LIBS} iconv)
else()
    target_link_libraries(qr_smoke PRIVATE
        "-Wl,--start-group"
        ${OpenCV_LIBS}
        "-Wl,--end-group"
    )
endif()

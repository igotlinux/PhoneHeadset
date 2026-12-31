cmake_minimum_required(VERSION 3.18)
project(phoneheadset_whisper C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Static, portable Apple Silicon build with embedded Metal shaders
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(WHISPER_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(WHISPER_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(WHISPER_BUILD_SERVER OFF CACHE BOOL "" FORCE)
set(WHISPER_ALL_WARNINGS OFF CACHE BOOL "" FORCE)
set(GGML_ALL_WARNINGS OFF CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)

if (APPLE)
  set(GGML_METAL ON CACHE BOOL "" FORCE)
  set(GGML_METAL_EMBED_LIBRARY ON CACHE BOOL "" FORCE)
  set(GGML_METAL_MACOSX_VERSION_MIN "13.0" CACHE STRING "" FORCE)
  set(GGML_ACCELERATE ON CACHE BOOL "" FORCE)
  set(GGML_BLAS ON CACHE BOOL "" FORCE)
  set(GGML_BLAS_VENDOR "Apple" CACHE STRING "" FORCE)
endif()

set(WHISPER_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/whisper.cpp")
add_subdirectory("${WHISPER_ROOT}" "${CMAKE_CURRENT_BINARY_DIR}/whisper_build" EXCLUDE_FROM_ALL)

add_executable(phoneheadset-whisper
  main.cpp
)

target_include_directories(phoneheadset-whisper PRIVATE
  "${WHISPER_ROOT}/include"
  "${WHISPER_ROOT}/ggml/include"
)

target_link_libraries(phoneheadset-whisper PRIVATE
  whisper
)

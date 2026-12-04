cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "universal_pip")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "universal_pip_plugin")

add_library(${PLUGIN_NAME} SHARED
  "include/universal_pip/universal_pip_plugin_c_api.h"
  "universal_pip_plugin_c_api.cpp"
  "universal_pip_plugin.cpp"
  "universal_pip_plugin.h"
)

apply_standard_settings(${PLUGIN_NAME})

set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)

set(universal_pip_bundled_libraries "" PARENT_SCOPE)

# The simulation core (docs/ENGINE.md): plain C++20 and the standard library,
# no Godot headers. A static library, and a test program that runs without
# Godot. native/ (scons) compiles the same sources into the GDExtension.
#
#   cmake -S engine -B engine/build && cmake --build engine/build && ctest --test-dir engine/build
cmake_minimum_required(VERSION 3.20)
project(argentao_engine CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

file(GLOB ENGINE_SOURCES CONFIGURE_DEPENDS src/*.cpp)
add_library(argentao_engine STATIC ${ENGINE_SOURCES})
target_include_directories(argentao_engine PUBLIC include)
target_compile_options(argentao_engine PRIVATE -Wall -Wextra -Werror -ffp-contract=off)

file(GLOB TEST_SOURCES CONFIGURE_DEPENDS tests/*.cpp)
add_executable(engine_tests ${TEST_SOURCES})
target_link_libraries(engine_tests PRIVATE argentao_engine)
target_compile_definitions(engine_tests PRIVATE ARGENTAO_ROOT="${CMAKE_CURRENT_SOURCE_DIR}/..")
target_compile_options(engine_tests PRIVATE -Wall -Wextra -Werror)

add_executable(content_hash apps/content_hash.cpp)
target_link_libraries(content_hash PRIVATE argentao_engine)
target_compile_options(content_hash PRIVATE -Wall -Wextra -Werror)

enable_testing()
add_test(NAME engine_tests COMMAND engine_tests)

add_executable(load_dump apps/load_dump.cpp)
target_link_libraries(load_dump PRIVATE argentao_engine)
target_compile_options(load_dump PRIVATE -Wall -Wextra -Werror)

add_executable(dice_dump apps/dice_dump.cpp)
target_link_libraries(dice_dump PRIVATE argentao_engine)
target_compile_options(dice_dump PRIVATE -Wall -Wextra -Werror)

add_executable(replay apps/replay.cpp)
target_link_libraries(replay PRIVATE argentao_engine)
target_compile_options(replay PRIVATE -Wall -Wextra -Werror)

add_executable(intern_dump apps/intern_dump.cpp)
target_link_libraries(intern_dump PRIVATE argentao_engine)
target_compile_options(intern_dump PRIVATE -Wall -Wextra -Werror)

add_executable(percept_shadow apps/percept_shadow.cpp)
target_link_libraries(percept_shadow PRIVATE argentao_engine)
target_compile_options(percept_shadow PRIVATE -Wall -Wextra -Werror)
add_executable(zone_shadow apps/zone_shadow.cpp)
target_link_libraries(zone_shadow PRIVATE argentao_engine)
target_compile_options(zone_shadow PRIVATE -Wall -Wextra -Werror)

add_executable(body_blocks apps/body_blocks.cpp)
target_link_libraries(body_blocks PRIVATE argentao_engine)
target_compile_options(body_blocks PRIVATE -Wall -Wextra -Werror)

add_executable(snapshot_check apps/snapshot_check.cpp)
target_link_libraries(snapshot_check PRIVATE argentao_engine)
target_compile_options(snapshot_check PRIVATE -Wall -Wextra -Werror)

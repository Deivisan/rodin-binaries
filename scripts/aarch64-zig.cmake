# Toolchain CMake para o rodin (aarch64, Cortex-A725, glibc 2.43) via Zig.
# Uso: cmake -DCMAKE_TOOLCHAIN_FILE=scripts/aarch64-zig.cmake ...
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(_rodin_zig "${CMAKE_CURRENT_LIST_DIR}")
set(CMAKE_C_COMPILER "${_rodin_zig}/zig-cc")
set(CMAKE_CXX_COMPILER "${_rodin_zig}/zig-cxx")
set(CMAKE_AR "${_rodin_zig}/zig-ar")
set(CMAKE_RANLIB "${_rodin_zig}/zig-ranlib")
set(CMAKE_STRIP "${_rodin_zig}/zig-strip")

# Nada de header/lib do host: só o que o Zig fornece para o alvo.
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

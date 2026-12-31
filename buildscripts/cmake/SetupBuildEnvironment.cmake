# SPDX-License-Identifier: GPL-3.0-only
# MuseScore-Studio-CLA-applies
#
# MuseScore Studio
# Music Composition & Notation
#
# Copyright (C) 2024 MuseScore Limited and others
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License version 3 as
# published by the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

include(GetCompilerInfo)
include(GetBuildType)

# Unity build defaults
if(NOT DEFINED CMAKE_UNITY_BUILD_BATCH_SIZE)
    set(CMAKE_UNITY_BUILD_BATCH_SIZE 12)
endif()

# Debug/no-debug options
add_compile_definitions($<$<CONFIG:Debug>:QT_QML_DEBUG>)

add_compile_definitions($<$<NOT:$<CONFIG:Debug>>:QT_NO_DEBUG>)
if(MUSE_COMPILE_ASSERTS)
    # QT_NO_DEBUG stays, because the Qt libraries are release ones
    add_compile_definitions(QT_FORCE_ASSERTS)
    # CMake puts NDEBUG into the default flags of the optimized configurations
    foreach(_lang C CXX OBJC OBJCXX)
        foreach(_config RELEASE RELWITHDEBINFO MINSIZEREL)
            string(REGEX REPLACE "[/-]DNDEBUG" "" CMAKE_${_lang}_FLAGS_${_config} "${CMAKE_${_lang}_FLAGS_${_config}}")
        endforeach()
    endforeach()
else()
    add_compile_definitions($<$<NOT:$<CONFIG:Debug>>:NDEBUG>)
endif()

# String debug hack
if(MUSE_COMPILE_STRING_DEBUG_HACK AND CC_IS_CLANG)
    add_compile_definitions($<$<CONFIG:Debug>:MUSE_STRING_DEBUG_HACK>)
endif()

# Shared libraries
set(BUILD_SHARED_LIBS OFF)
set(SHARED_LIBS_INSTALL_DESTINATION ${CMAKE_INSTALL_PREFIX}/bin)

if(MUSE_COMPILE_USE_SHARED_LIBS_IN_DEBUG AND BUILD_IS_DEBUG)
    if(CC_IS_GCC OR CC_IS_MINGW)
        set(BUILD_SHARED_LIBS ON)
    endif()
endif()

# Address Sanitizer
if(MUSE_COMPILE_ASAN)
    if(CC_IS_CLANG OR CC_IS_GCC OR CC_IS_MINGW)
        add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fsanitize=address>)
        add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fno-omit-frame-pointer>)
        add_link_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fsanitize=address>)

        # The check for using stack variables after the function has returned
        if(CC_IS_CLANG AND CMAKE_SYSTEM_NAME STREQUAL "Darwin")
            # is off at run time on macOS anyway, without it the files compile faster
            add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fsanitize-address-use-after-return=never>)
        elseif(CC_IS_GCC AND CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|arm64")
            # makes programs up to 80 times slower with GCC on arm64
            add_compile_options("$<$<COMPILE_LANGUAGE:C,CXX>:SHELL:--param asan-use-after-return=0>")
        endif()

        add_compile_options($<$<COMPILE_LANGUAGE:Swift>:-sanitize=address>)
        add_link_options($<$<COMPILE_LANGUAGE:Swift>:-sanitize=address>)
    elseif(CC_IS_MSVC)
        add_compile_options("/fsanitize=address")
        # Prebuilt dependencies are built without ASan, and MSVC refuses to link them with annotated containers
        add_compile_definitions(_DISABLE_STL_ANNOTATION _DISABLE_VECTOR_ANNOTATION _DISABLE_STRING_ANNOTATION _DISABLE_OPTIONAL_ANNOTATION)
    endif()
endif()

# Undefined Behavior Sanitizer
if(MUSE_COMPILE_UBSAN)
    if(CC_IS_CLANG OR CC_IS_GCC)
        add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fsanitize=undefined>)
        add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fno-omit-frame-pointer>)
        if(NOT MUSE_COMPILE_UBSAN_RECOVER)
            # Make an error fail the test instead of only printing it
            add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fno-sanitize-recover=undefined>)
        endif()
        # rpcpacker_tests.cpp lays out types with #pragma pack(1) on purpose
        add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fno-sanitize=alignment>)
        # KDDockWidgets calls virtual functions from constructors, and Interactive uses qApp
        # as QApplication while the tests run with QGuiApplication
        add_compile_options($<$<COMPILE_LANGUAGE:CXX,OBJCXX>:-fno-sanitize=vptr>)
        if(MUSE_COMPILE_ASAN)
            # ASan finds most of these errors too, and without them UBSan adds almost nothing to the compile time
            add_compile_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fno-sanitize=null,object-size,pointer-overflow>)
        endif()
        add_link_options($<$<COMPILE_LANGUAGE:C,CXX,OBJC,OBJCXX>:-fsanitize=undefined>)

        add_compile_options($<$<COMPILE_LANGUAGE:Swift>:-sanitize=undefined>)
        add_link_options($<$<COMPILE_LANGUAGE:Swift>:-sanitize=undefined>)
    else()
        message(WARNING "MUSE_COMPILE_UBSAN needs Clang or GCC")
    endif()
endif()

# GCC gives false positives of this warning in standard headers when the sanitizers are on,
# and some dependencies treat warnings as errors
if(CC_IS_GCC AND (MUSE_COMPILE_ASAN OR MUSE_COMPILE_UBSAN))
    add_compile_options($<$<COMPILE_LANGUAGE:C,CXX>:-Wno-error=maybe-uninitialized>)
endif()

# MSVC-specific
if(CC_IS_MSVC)
    add_compile_options("/EHsc")
    add_compile_options("/utf-8")
    add_compile_options("/MP")
    add_compile_options("/bigobj")

    add_compile_definitions(WIN32 _WINDOWS)
    add_compile_definitions(_UNICODE UNICODE)
    add_compile_definitions(_USE_MATH_DEFINES)
    add_compile_definitions(NOMINMAX)
    
    add_link_options("/NODEFAULTLIB:LIBCMT")
endif()

# MinGW-specific
if(CC_IS_MINGW)
    # https://musescore.org/node/22048
    add_compile_options(-mno-ms-bitfields)
    add_compile_definitions(_UNICODE UNICODE)
endif()

# Wasm-specific
if(CC_IS_EMCC)

    if(MUSE_ARTIFACTS_DIR)
        set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${MUSE_ARTIFACTS_DIR})
    else()
        set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_SOURCE_DIR}/build.artifacts)
    endif()

    set(EMCC_COMPILE_FLAGS "-s USE_ZLIB=1 -O2")
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} ${EMCC_COMPILE_FLAGS}")

    if (BUILD_IS_DEBUG)
        set(EMCC_LINKER_FLAGS -O0)
    else()
        set(EMCC_LINKER_FLAGS -Os)
    endif()


endif(CC_IS_EMCC)

# Warnings
include(SetupCompileWarnings)

# User overrides
if(EXISTS "${CMAKE_CURRENT_LIST_DIR}/SetupBuildEnvironment.user.cmake")
    include(${CMAKE_CURRENT_LIST_DIR}/SetupBuildEnvironment.user.cmake)
endif()

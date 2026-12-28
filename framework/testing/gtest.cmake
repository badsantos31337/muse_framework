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

## Setup
# set(MODULE_TEST somename)          - set module (target) name
# set(MODULE_TEST_INCLUDE ...)       - set include (by default see below include_directories)
# set(MODULE_TEST_DEF ...)           - set definitions
# set(MODULE_TEST_SRC ...)           - set sources and headers files
# set(MODULE_TEST_LINK ...)          - set libraries for link
# set(MODULE_TEST_DATA_ROOT ...)     - set test data root path

# After all the settings you need to do:
# include(${PROJECT_SOURCE_DIR}/framework/testing/gtest.cmake)

message(STATUS "Configuring ${MODULE_TEST}")

get_property(gmock_LIBS GLOBAL PROPERTY gmock_LIBS)
get_property(gmock_INCLUDE_DIRS GLOBAL PROPERTY gmock_INCLUDE_DIRS)

# gmain, environment and the precompiled header are the same for all tests
if (NOT TARGET muse_test_main)
    add_library(muse_test_main OBJECT
        ${CMAKE_CURRENT_LIST_DIR}/gmain.cpp
        ${CMAKE_CURRENT_LIST_DIR}/environment.cpp
        ${CMAKE_CURRENT_LIST_DIR}/environment.h
    )
    target_include_directories(muse_test_main PRIVATE
        ${PROJECT_BINARY_DIR}
        ${PROJECT_SOURCE_DIR}/src
        ${MUSE_FRAMEWORK_PATH}
        ${MUSE_FRAMEWORK_PATH}/framework
        ${MUSE_FRAMEWORK_PATH}/framework/global
    )
    target_link_libraries(muse_test_main PRIVATE gmock muse_global)
    target_warnings_as_errors(muse_test_main)
    # A precompiled header can only be used with the same flags
    if (MUSE_ENABLE_UNIT_TESTS_CODE_COVERAGE)
        target_compile_options(muse_test_main PRIVATE -fprofile-arcs -ftest-coverage --coverage)
    endif()
    if (MUSE_COMPILE_USE_PCH)
        target_link_libraries(muse_test_main PRIVATE muse_pch)
        target_precompile_headers_clang_ccache(muse_test_main PRIVATE
            ${MUSE_FRAMEWORK_PATH}/buildscripts/pch/pch.h <gtest/gtest.h> <gmock/gmock.h>)
    endif()
endif()

add_executable(${MODULE_TEST}
    ${MODULE_TEST_SRC}
    $<TARGET_OBJECTS:muse_test_main>
    )

if (MUSE_COMPILE_USE_PCH)
    target_precompile_headers_clang_ccache(${MODULE_TEST} REUSE_FROM muse_test_main)
    target_link_libraries(${MODULE_TEST} muse_pch)
endif()

get_property(_gtest_src GLOBAL PROPERTY googletest_SOURCE_DIR)
target_include_directories(${MODULE_TEST} PRIVATE
    ${PROJECT_BINARY_DIR}
    ${CMAKE_CURRENT_BINARY_DIR}

    ${PROJECT_SOURCE_DIR}/src

    ${MUSE_FRAMEWORK_PATH}
    ${MUSE_FRAMEWORK_PATH}/framework
    ${MUSE_FRAMEWORK_PATH}/framework/global
    ${_gtest_src}/googletest/googletest/include

    # compat
    ${MUSE_FRAMEWORK_PATH}/src
    ${MUSE_FRAMEWORK_PATH}/src/framework
    ${MUSE_FRAMEWORK_PATH}/src/framework/global
    # end compat

    ${MODULE_TEST_INCLUDE}
)

target_compile_definitions(${MODULE_TEST} PRIVATE
    ${MODULE_TEST_DEF}
    ${MODULE_TEST}_DATA_ROOT="${MODULE_TEST_DATA_ROOT}"
)
target_warnings_as_errors(${MODULE_TEST})

if (MUSE_ENABLE_UNIT_TESTS_CODE_COVERAGE)
    set(COVERAGE_FLAGS -fprofile-arcs -ftest-coverage --coverage)
    target_compile_options(${MODULE_TEST} PRIVATE ${COVERAGE_FLAGS})
    target_link_options(${MODULE_TEST} PRIVATE --coverage)
endif()

find_package(Qt6Core REQUIRED)
find_package(Qt6Gui REQUIRED)

target_link_libraries(${MODULE_TEST}
    Qt6::Core
    Qt6::Gui
    gmock
    muse_global
    ${MODULE_TEST_LINK}
    ${COVERAGE_FLAGS}
    )

add_test(NAME ${MODULE_TEST} COMMAND ${MODULE_TEST})

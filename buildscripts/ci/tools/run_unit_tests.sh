#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# MuseScore-Studio-CLA-applies
#
# MuseScore Studio
# Music Composition & Notation
#
# Copyright (C) 2026 MuseScore Limited and others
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

# Runs the unit tests of an existing build on any platform.
# Usage: run_unit_tests.sh <build dir>

BUILD_DIR="${1:?build dir is not set}"

export GTEST_OUTPUT=xml:test-results
export GTEST_COLOR=1

# Run the tests in "minimal" platform for headless systems, with fonts handling
export QT_QPA_PLATFORM=minimal:enable_fonts

export ASAN_OPTIONS=detect_leaks=0:new_delete_type_mismatch=0
export UBSAN_OPTIONS=print_stacktrace=1

if [ "${RUNNER_OS:-}" == "Windows" ]; then
    # The ASan runtime is a DLL next to the compiler
    VS_DIR="$("/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe" -latest -products '*' -property installationPath)"
    ARCH=x64
    if [ "${RUNNER_ARCH:-}" == "ARM64" ]; then ARCH=arm64; fi
    ASAN_DLL="$(find "$(cygpath -u "$VS_DIR")/VC/Tools/MSVC" -ipath "*/Host$ARCH/$ARCH/clang_rt.asan_dynamic*.dll" | sort | tail -n 1)"
    if [ -n "$ASAN_DLL" ]; then PATH="$(dirname "$ASAN_DLL"):$PATH"; fi
fi

ctest --test-dir "$BUILD_DIR" --output-on-failure --timeout 1200 --parallel 2

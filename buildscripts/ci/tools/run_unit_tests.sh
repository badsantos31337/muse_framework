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

export ASAN_OPTIONS=detect_leaks=0:new_delete_type_mismatch=0:handle_abort=1
export UBSAN_OPTIONS=print_stacktrace=1

# The libraries of the dependencies are not next to the tests, and the Linux apps are built without rpath
DEPS_DIR="$(cd "$BUILD_DIR/_deps" && pwd)"
add_deps() { # <variable> <library name pattern>
    local dir
    while IFS= read -r dir; do
        export "$1=$dir${!1:+:${!1}}"
    done < <(find "$DEPS_DIR" -maxdepth 4 -name "$2" -exec dirname {} \; | sort -u)
}

if [ "${RUNNER_OS:-}" == "Linux" ]; then add_deps LD_LIBRARY_PATH 'lib*.so*'; fi

if [ "${RUNNER_OS:-}" == "Windows" ]; then
    add_deps PATH '*.dll'

    ASAN_DLL="$(bash "$(dirname "${BASH_SOURCE[0]}")/../windows/find_asan_runtime.sh")"
    if [ -n "$ASAN_DLL" ]; then PATH="$(dirname "$ASAN_DLL"):$PATH"; fi

    # ASan records the stack of every allocation, which takes half of the time of the tests on x64
    FULL_ASAN_OPTIONS="$ASAN_OPTIONS"
    export ASAN_OPTIONS="$ASAN_OPTIONS:malloc_context_size=0"
fi

LOG="$BUILD_DIR/Testing/Temporary/LastTest.log"

ctest --test-dir "$BUILD_DIR" --no-tests=error --output-on-failure --timeout 900 --parallel 4
RESULT=$?

if [ -n "${FULL_ASAN_OPTIONS:-}" ] && grep -q 'ERROR: AddressSanitizer' "$LOG"; then
    echo "ASan found an error: the failed tests run again to show where the memory was allocated and freed"
    ASAN_OPTIONS="$FULL_ASAN_OPTIONS" ctest --test-dir "$BUILD_DIR" --rerun-failed --output-on-failure --timeout 900 --parallel 4
fi

# UBSan reports errors without failing the test, so that the tests after it still run
if grep -q 'runtime error:' "$LOG"; then
    echo "::error::UBSan found undefined behavior, see the list below"
    grep -hoE '[^ ]+:[0-9]+:[0-9]+: runtime error: .*' "$LOG" | sort | uniq -c | sort -rn
    RESULT=1
fi

exit $RESULT

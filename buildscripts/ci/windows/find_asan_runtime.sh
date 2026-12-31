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


# Prints the path of the ASan runtime DLL, which is next to the compiler

VS_DIR="$("/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe" -latest -products '*' -property installationPath | tr -d '\r')"
ARCH=x64
if [ "${RUNNER_ARCH:-}" == "ARM64" ]; then ARCH=arm64; fi
find "$(cygpath -u "$VS_DIR")/VC/Tools/MSVC" -ipath "*/Host$ARCH/$ARCH/clang_rt.asan_dynamic*.dll" ! -iname '*dbg*' | sort | tail -n 1

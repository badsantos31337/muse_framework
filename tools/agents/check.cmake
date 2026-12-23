# Checks a change before it goes to review. One entry point for people, agents,
# hooks and CI, for Muse Framework and the consumers that include it as muse/.
#
#   cmake -P [muse/]tools/agents/check.cmake [<step>...] [options]
#
# Steps (default: format rules):
#   format   C++ files of the change are formatted (uncrustify); changes nothing
#   rules    added lines of the change against the rule tables: rules/*.cmake
#            here and tools/agents/rules.cmake in a consumer
#   build    incremental build of --build-dir (ninja rebuilds what is affected)
#   tests    build, then ctest in --build-dir
# Options:
#   --base <ref>        compare the working tree with the merge base of HEAD and
#                       this ref (default: upstream/main, upstream/master,
#                       origin/main, origin/master: the first that exists)
#   --range <a>..<b>    check committed changes instead of the working tree
#   --diff <file>       rules only: check a unified diff (used by the tests)
#   --build-dir <dir>   default: build/debug
#   --tests <regex>     passed to ctest -R
#   --strict            warnings fail too
#
# Exit code is not 0 if a step fails. Output: one line per finding,
#   <file>:<line>: <error|warning>: <message> [<rule>]
# Silence a finding with NOLINT(<rule>) in a comment on the line.

cmake_minimum_required(VERSION 3.20)

if(NOT DEFINED CMAKE_SCRIPT_MODE_FILE)
    message(FATAL_ERROR "This file is a script")
endif()

get_filename_component(MF_ROOT "${CMAKE_CURRENT_LIST_DIR}/../.." REALPATH)
include("${CMAKE_CURRENT_LIST_DIR}/diff_rules.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/hooks/cpp_style.cmake")

# --- Arguments (everything after -P <script>)

set(steps "")
set(opt_base "")
set(opt_range "")
set(opt_diff "")
set(opt_build_dir "")
set(opt_tests "")
set(opt_strict OFF)
set(script_seen OFF)
set(pending "")
math(EXPR last_arg "${CMAKE_ARGC} - 1")
foreach(i RANGE ${last_arg})
    set(arg "${CMAKE_ARGV${i}}")
    if(NOT script_seen)
        if(arg STREQUAL "-P")
            set(script_seen ON)
            set(pending "script")
        endif()
    elseif(pending STREQUAL "script")
        set(pending "")
    elseif(pending)
        set(opt_${pending} "${arg}")
        set(pending "")
    elseif(arg STREQUAL "--base")
        set(pending "base")
    elseif(arg STREQUAL "--range")
        set(pending "range")
    elseif(arg STREQUAL "--diff")
        set(pending "diff")
    elseif(arg STREQUAL "--build-dir")
        set(pending "build_dir")
    elseif(arg STREQUAL "--tests")
        set(pending "tests")
    elseif(arg STREQUAL "--strict")
        set(opt_strict ON)
    elseif(arg MATCHES "^(format|rules|build|tests)$")
        list(APPEND steps "${arg}")
    else()
        message(FATAL_ERROR "Unknown argument: ${arg}")
    endif()
endforeach()
if(pending)
    message(FATAL_ERROR "Missing value for --${pending}")
endif()
if(NOT steps)
    set(steps format rules)
endif()

# --- What changed

execute_process(COMMAND git rev-parse --show-toplevel
    OUTPUT_VARIABLE TOP OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "Not in a git repository")
endif()
file(REAL_PATH "${TOP}" TOP)

if(opt_diff)
    if(NOT steps STREQUAL "rules")
        message(FATAL_ERROR "--diff works with the rules step only")
    endif()
elseif(opt_range)
    if(NOT opt_range MATCHES "^(.+)\\.\\.(.+)$")
        message(FATAL_ERROR "--range needs <a>..<b>")
    endif()
    set(DIFF_ARGS "${CMAKE_MATCH_1}" "${CMAKE_MATCH_2}")
else()
    if(NOT opt_base)
        foreach(ref upstream/main upstream/master origin/main origin/master)
            execute_process(COMMAND git rev-parse -q --verify "${ref}"
                RESULT_VARIABLE rc OUTPUT_QUIET ERROR_QUIET)
            if(rc EQUAL 0)
                set(opt_base "${ref}")
                break()
            endif()
        endforeach()
    endif()
    execute_process(COMMAND git merge-base HEAD "${opt_base}"
        OUTPUT_VARIABLE merge_base OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE rc)
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "No merge base with '${opt_base}'; pass --base <ref>")
    endif()
    set(DIFF_ARGS "${merge_base}")
endif()

# --- Steps

set(failed "")
set(errors 0)
set(warnings 0)

if("format" IN_LIST steps)
    if(opt_range)
        message(FATAL_ERROR "format checks the working tree; it can't be used with --range")
    endif()
    execute_process(COMMAND git -c core.quotepath=off -C "${TOP}" diff --name-only --diff-filter=ACMR ${DIFF_ARGS}
        OUTPUT_VARIABLE changed)
    execute_process(COMMAND git -c core.quotepath=off -C "${TOP}" ls-files --others --exclude-standard
        OUTPUT_VARIABLE untracked)
    string(REPLACE "\n" ";" changed "${changed}${untracked}")
    set(cpp_files "")
    foreach(rel ${changed})
        if(rel STREQUAL "" OR IS_DIRECTORY "${TOP}/${rel}")
            continue()
        endif()
        file(REAL_PATH "${TOP}/${rel}" abs)
        muse_cpp_style_applies("${abs}" "${TOP}" applies)
        if(applies)
            list(APPEND cpp_files "${rel}")
        endif()
    endforeach()
    set(unformatted 0)
    if(cpp_files)
        include("${MF_ROOT}/tools/codestyle/uncrustify.cmake") # sets UNCRUSTIFY_BIN
        foreach(rel ${cpp_files})
            execute_process(
                COMMAND "${UNCRUSTIFY_BIN}" -q --check -c "${MF_ROOT}/tools/codestyle/uncrustify_muse.cfg" -f "${TOP}/${rel}"
                RESULT_VARIABLE rc OUTPUT_QUIET ERROR_QUIET)
            if(NOT rc EQUAL 0)
                message("${rel}:1: error: not formatted, run cmake -P ${MF_ROOT}/tools/codestyle/format_file.cmake [format]")
                math(EXPR unformatted "${unformatted} + 1")
            endif()
        endforeach()
    endif()
    list(LENGTH cpp_files n)
    message("format: ${n} C++ files, ${unformatted} not formatted")
    if(unformatted GREATER 0)
        list(APPEND failed format)
    endif()
endif()

if("rules" IN_LIST steps)
    file(GLOB rule_files "${CMAKE_CURRENT_LIST_DIR}/rules/*.cmake")
    if(NOT TOP STREQUAL MF_ROOT AND EXISTS "${TOP}/tools/agents/rules.cmake")
        list(APPEND rule_files "${TOP}/tools/agents/rules.cmake")
    endif()
    foreach(rule_file ${rule_files})
        include("${rule_file}")
    endforeach()
    muse_check_rules("${TOP}" errors warnings)
    message("rules: ${errors} errors, ${warnings} warnings")
    if(errors GREATER 0 OR (opt_strict AND warnings GREATER 0))
        list(APPEND failed rules)
    endif()
endif()

if("build" IN_LIST steps OR "tests" IN_LIST steps)
    if(NOT opt_build_dir)
        set(opt_build_dir "${TOP}/build/debug")
    endif()
    if(NOT EXISTS "${opt_build_dir}/CMakeCache.txt")
        message(FATAL_ERROR "No configured build in ${opt_build_dir}; see docs/build.md")
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" --build "${opt_build_dir}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc EQUAL 0)
        string(REGEX MATCHALL "[^\n]*(error|FAILED)[^\n]*" lines "${out}")
        list(SUBLIST lines 0 30 lines)
        list(JOIN lines "\n" text)
        message("${text}\nbuild: FAILED")
        list(APPEND failed build)
    else()
        message("build: ok")
        if("tests" IN_LIST steps)
            set(filter "")
            if(opt_tests)
                set(filter -R "${opt_tests}")
            endif()
            if(NOT DEFINED ENV{QT_QPA_PLATFORM})
                set(ENV{QT_QPA_PLATFORM} "minimal:enable_fonts")
            endif()
            cmake_host_system_information(RESULT cores QUERY NUMBER_OF_LOGICAL_CORES)
            execute_process(COMMAND ctest --output-on-failure -j${cores} ${filter}
                WORKING_DIRECTORY "${opt_build_dir}"
                RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE out)
            if(NOT rc EQUAL 0)
                string(LENGTH "${out}" len)
                if(len GREATER 6000)
                    math(EXPR from "${len} - 6000")
                    string(SUBSTRING "${out}" ${from} -1 out)
                endif()
                message("${out}")
                list(APPEND failed tests)
            else()
                string(REGEX MATCH "[0-9]+% tests passed[^\n]*" summary "${out}")
                message("tests: ${summary}")
            endif()
        endif()
    endif()
endif()

if(failed)
    list(JOIN failed ", " failed)
    message(FATAL_ERROR "check failed: ${failed}")
endif()

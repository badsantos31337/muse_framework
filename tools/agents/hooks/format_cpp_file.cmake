# Claude Code PostToolUse hook: formats the C++ file that an Edit, Write or
# MultiEdit tool call has just changed, using tools/codestyle/format_file.cmake.
#
# Reads the hook input JSON from stdin and takes tool_input.file_path from it.
# Skips files that are not .h/.hpp/.cpp, files outside this repository and
# files under a directory marked with .untidy (same rule as format_dir.cmake).
# Exits non-zero with a message if the input cannot be read or formatting
# fails (for example, uncrustify cannot be found or fetched).
#
# Usage: cmake -P tools/agents/hooks/format_cpp_file.cmake < hook_input.json

cmake_minimum_required(VERSION 3.20) # string(JSON), cmake_path

if(NOT DEFINED CMAKE_SCRIPT_MODE_FILE)
    message(FATAL_ERROR "This file is a script")
endif()

get_filename_component(REPO_ROOT "${CMAKE_CURRENT_LIST_DIR}/../../.." ABSOLUTE)
file(REAL_PATH "${REPO_ROOT}" REPO_ROOT)

# cmake -P has no command to read stdin, so let `cat` copy it
# (on Windows, `cat` comes with Git for Windows, which runs the hooks)
execute_process(
    COMMAND cat
    OUTPUT_VARIABLE HOOK_INPUT
    RESULT_VARIABLE CAT_RESULT
)
if(NOT CAT_RESULT EQUAL 0)
    message(FATAL_ERROR "format_cpp_file: cannot read the hook input from stdin (cat: ${CAT_RESULT})")
endif()

string(JSON FILE_PATH ERROR_VARIABLE JSON_ERROR GET "${HOOK_INPUT}" tool_input file_path)
if(JSON_ERROR)
    message(FATAL_ERROR "format_cpp_file: no tool_input.file_path in the hook input: ${JSON_ERROR}")
endif()

get_filename_component(FILE_EXT "${FILE_PATH}" LAST_EXT)
string(TOLOWER "${FILE_EXT}" FILE_EXT)
if(NOT FILE_EXT MATCHES "^\\.(h|hpp|cpp)$")
    return()
endif()

# Normalize: backslashes to slashes, Git Bash /c/... to C:/..., relative to absolute
file(TO_CMAKE_PATH "${FILE_PATH}" FILE_PATH)
if(WIN32 AND FILE_PATH MATCHES "^/([a-zA-Z])/")
    string(REGEX REPLACE "^/([a-zA-Z])/" "\\1:/" FILE_PATH "${FILE_PATH}")
endif()
if(DEFINED ENV{CLAUDE_PROJECT_DIR})
    file(TO_CMAKE_PATH "$ENV{CLAUDE_PROJECT_DIR}" BASE_DIR)
else()
    set(BASE_DIR "${REPO_ROOT}")
endif()
cmake_path(ABSOLUTE_PATH FILE_PATH BASE_DIRECTORY "${BASE_DIR}" NORMALIZE)

if(NOT EXISTS "${FILE_PATH}")
    return()
endif()
file(REAL_PATH "${FILE_PATH}" FILE_PATH)

set(CMP_ROOT "${REPO_ROOT}")
set(CMP_FILE "${FILE_PATH}")
if(WIN32)
    string(TOLOWER "${CMP_ROOT}" CMP_ROOT)
    string(TOLOWER "${CMP_FILE}" CMP_FILE)
endif()
cmake_path(IS_PREFIX CMP_ROOT "${CMP_FILE}" NORMALIZE IN_REPO)
if(NOT IN_REPO)
    return()
endif()

# Directories with a .untidy file are excluded from formatting
cmake_path(GET FILE_PATH PARENT_PATH DIR)
while(TRUE)
    if(EXISTS "${DIR}/.untidy")
        return()
    endif()
    if(DIR STREQUAL REPO_ROOT)
        break()
    endif()
    cmake_path(GET DIR PARENT_PATH PARENT)
    if(PARENT STREQUAL DIR)
        break()
    endif()
    set(DIR "${PARENT}")
endwhile()

execute_process(
    COMMAND "${CMAKE_COMMAND}" -P "${REPO_ROOT}/tools/codestyle/format_file.cmake" "${FILE_PATH}"
    WORKING_DIRECTORY "${REPO_ROOT}"
    RESULT_VARIABLE FORMAT_RESULT
    OUTPUT_VARIABLE FORMAT_OUTPUT
    ERROR_VARIABLE FORMAT_OUTPUT
)
if(NOT FORMAT_RESULT EQUAL 0)
    message(FATAL_ERROR
        "format_cpp_file: formatting ${FILE_PATH} failed (${FORMAT_RESULT}). "
        "Is uncrustify available from muse_deps? Output:\n${FORMAT_OUTPUT}")
endif()

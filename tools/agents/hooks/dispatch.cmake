# Entry point for all Claude Code hooks of Muse Framework and the apps that
# include it as the muse/ submodule (MuseScore Studio, Audacity).
#
# A project registers this script in its committed .claude/settings.json;
# this script decides which handlers to run, so new handlers reach the apps
# with a submodule update:
#
#   Muse Framework: cmake -P "$CLAUDE_PROJECT_DIR/tools/agents/hooks/dispatch.cmake" || exit 2
#   app:            cmake -P "$CLAUDE_PROJECT_DIR/muse/tools/agents/hooks/dispatch.cmake" || exit 2
#
# The PreToolUse registration for Bash starts cmake only for commands that
# contain "commit" (a bash `case` in the hook command), since starting cmake
# costs about 0.2 s on Windows; this script then checks the command exactly.
#
# Reads the hook input JSON from stdin and routes on hook_event_name and
# tool_name. Handlers are functions in files next to this one. They get the
# input in HOOK_INPUT and the paths in MF_ROOT and PROJECT_DIR (both real
# paths). A handler that fails, or refuses the tool call, calls
# message(FATAL_ERROR); with `|| exit 2` in the hook command, Claude Code then
# shows the message to the agent and, for PreToolUse, blocks the call.

cmake_minimum_required(VERSION 3.20) # string(JSON), cmake_path

if(NOT DEFINED CMAKE_SCRIPT_MODE_FILE)
    message(FATAL_ERROR "This file is a script")
endif()

# Backslashes to slashes, Git Bash style /c/Users/... to C:/Users/...
function(muse_hook_normalize_path var)
    set(path "${${var}}")
    file(TO_CMAKE_PATH "${path}" path)
    if(WIN32 AND path MATCHES "^/([a-zA-Z])/")
        string(REGEX REPLACE "^/([a-zA-Z])/" "\\1:/" path "${path}")
    endif()
    set(${var} "${path}" PARENT_SCOPE)
endfunction()

# --- Paths

get_filename_component(MF_ROOT "${CMAKE_CURRENT_LIST_DIR}/../../.." ABSOLUTE)
file(REAL_PATH "${MF_ROOT}" MF_ROOT)

if(DEFINED ENV{CLAUDE_PROJECT_DIR} AND NOT "$ENV{CLAUDE_PROJECT_DIR}" STREQUAL "")
    set(PROJECT_DIR "$ENV{CLAUDE_PROJECT_DIR}")
else()
    set(PROJECT_DIR "${CMAKE_CURRENT_SOURCE_DIR}") # current directory in script mode
endif()
muse_hook_normalize_path(PROJECT_DIR)
file(REAL_PATH "${PROJECT_DIR}" PROJECT_DIR)

# --- Hook input

# cmake -P has no command to read stdin, so let `cat` copy it
# (on Windows, `cat` comes with Git for Windows, which runs the hooks)
execute_process(
    COMMAND cat
    OUTPUT_VARIABLE HOOK_INPUT
    RESULT_VARIABLE CAT_RESULT
)
if(NOT CAT_RESULT EQUAL 0)
    message(FATAL_ERROR "muse hooks: cannot read the hook input from stdin (cat: ${CAT_RESULT})")
endif()

string(JSON HOOK_EVENT ERROR_VARIABLE JSON_ERROR GET "${HOOK_INPUT}" hook_event_name)
if(JSON_ERROR)
    message(FATAL_ERROR "muse hooks: no hook_event_name in the hook input: ${JSON_ERROR}")
endif()
string(JSON HOOK_TOOL ERROR_VARIABLE JSON_ERROR GET "${HOOK_INPUT}" tool_name)
if(JSON_ERROR)
    set(HOOK_TOOL "")
endif()

# --- Routes

if(HOOK_EVENT STREQUAL "PreToolUse" AND HOOK_TOOL STREQUAL "Bash")
    string(JSON HOOK_COMMAND ERROR_VARIABLE JSON_ERROR GET "${HOOK_INPUT}" tool_input command)
    if(NOT JSON_ERROR)
        # git [-C <dir>] [-c <name>=<value>] ... commit
        set(WS "[ \t\r\n]")
        if(HOOK_COMMAND MATCHES "(^|[;&|(]|${WS})git(${WS}+-[cC]${WS}+[^ \t\r\n;&|]+)*${WS}+commit(${WS}|[;&|)]|$)")
            include("${CMAKE_CURRENT_LIST_DIR}/cpp_style.cmake")
            include("${CMAKE_CURRENT_LIST_DIR}/commit_gate.cmake")
            muse_hook_commit_gate("${HOOK_COMMAND}")
        endif()
    endif()
endif()

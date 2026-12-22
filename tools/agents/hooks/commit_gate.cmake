# Hook handler, run by dispatch.cmake before a Bash tool call that runs
# `git commit`: formats the C++ files that the commit may contain, the same
# way MuseScore Studio's pre-commit hook does for people.
#
# Looks at the repository of the command's working directory (and of
# `git -C <dir>`), of the project and of the framework (muse/ in an app):
# - Staged files without unstaged changes are formatted and staged again.
# - Changed tracked files and new untracked files are formatted in place, so
#   that `git add ... && git commit` or `git commit -a` in the same command
#   (the hook runs before the command) takes them formatted.
# - If a staged file needs formatting and also has unstaged changes, the
#   commit is refused with a message, since staging it would also commit
#   those changes.

function(_muse_git out_var)
    execute_process(
        COMMAND git -c core.quotepath=off ${ARGN}
        RESULT_VARIABLE git_result
        OUTPUT_VARIABLE git_output
        ERROR_VARIABLE git_error
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
    if(NOT git_result EQUAL 0)
        message(FATAL_ERROR "muse hooks: git ${ARGN} failed (${git_result}): ${git_error}")
    endif()
    set(${out_var} "${git_output}" PARENT_SCOPE)
endfunction()

# Sets out_var to the repository top level of dir, or "" if dir is not in one
function(_muse_git_toplevel dir out_var)
    set(${out_var} "" PARENT_SCOPE)
    if(NOT IS_DIRECTORY "${dir}")
        return()
    endif()
    execute_process(
        COMMAND git -C "${dir}" rev-parse --show-toplevel
        RESULT_VARIABLE git_result
        OUTPUT_VARIABLE top
        ERROR_QUIET
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
    if(git_result EQUAL 0 AND top)
        file(REAL_PATH "${top}" top)
        set(${out_var} "${top}" PARENT_SCOPE)
    endif()
endfunction()

# Splits git's newline-separated output into a CMake list
function(_muse_lines text out_var)
    string(REPLACE ";" "\\;" text "${text}")
    string(REPLACE "\n" ";" text "${text}")
    set(${out_var} "${text}" PARENT_SCOPE)
endfunction()

function(muse_hook_commit_gate command)
    set(ws "[ \t\r\n]")

    # Working directory of the command
    string(JSON cwd ERROR_VARIABLE json_error GET "${HOOK_INPUT}" cwd)
    if(json_error OR cwd STREQUAL "")
        set(cwd "${PROJECT_DIR}")
    endif()
    muse_hook_normalize_path(cwd)

    set(dirs "${cwd}" "${PROJECT_DIR}" "${MF_ROOT}")
    if(command MATCHES "git${ws}+-C${ws}+[\"']?([^ \t\r\n\"';&|]+)")
        set(c_dir "${CMAKE_MATCH_1}")
        muse_hook_normalize_path(c_dir)
        cmake_path(ABSOLUTE_PATH c_dir BASE_DIRECTORY "${cwd}" NORMALIZE)
        list(APPEND dirs "${c_dir}")
    endif()

    set(tops "")
    foreach(dir ${dirs})
        _muse_git_toplevel("${dir}" top)
        if(top)
            list(APPEND tops "${top}")
        endif()
    endforeach()
    list(REMOVE_DUPLICATES tops)

    set(restaged "")
    set(formatted "")
    set(blocked "")
    foreach(top ${tops})
        _muse_git(staged -C "${top}" diff --cached --name-only --diff-filter=ACMR)
        _muse_lines("${staged}" staged)
        _muse_git(changed -C "${top}" diff --name-only --diff-filter=ACMR)
        _muse_lines("${changed}" changed)
        _muse_git(untracked -C "${top}" ls-files --others --exclude-standard)
        _muse_lines("${untracked}" untracked)

        # Staged files
        foreach(rel ${staged})
            set(abs "${top}/${rel}")
            if(NOT EXISTS "${abs}")
                continue()
            endif()
            file(REAL_PATH "${abs}" abs)
            muse_cpp_style_applies("${abs}" applies)
            if(NOT applies)
                continue()
            endif()

            if(NOT rel IN_LIST changed)
                muse_cpp_format("${abs}" was_changed)
                if(was_changed)
                    _muse_git(ignored -C "${top}" add -- "${rel}")
                    list(APPEND restaged "${abs}")
                endif()
                continue()
            endif()

            # Also has unstaged changes: check a copy of the staged version
            _muse_git(blob -C "${top}" rev-parse ":${rel}")
            get_filename_component(ext "${rel}" LAST_EXT)
            set(tmp_dir "${MF_ROOT}/_deps/muse_hooks")
            file(MAKE_DIRECTORY "${tmp_dir}")
            set(tmp "${tmp_dir}/staged${ext}")
            execute_process(
                COMMAND git -C "${top}" cat-file blob "${blob}"
                OUTPUT_FILE "${tmp}"
                RESULT_VARIABLE cat_result
            )
            if(NOT cat_result EQUAL 0)
                message(FATAL_ERROR "muse hooks: cannot read the staged ${rel}")
            endif()
            muse_cpp_format("${tmp}" was_changed)
            file(REMOVE "${tmp}")
            if(was_changed)
                list(APPEND blocked "${abs}")
            endif()
        endforeach()

        # Changed and new files in the working tree
        foreach(rel ${changed} ${untracked})
            set(abs "${top}/${rel}")
            if(NOT EXISTS "${abs}" OR IS_DIRECTORY "${abs}")
                continue()
            endif()
            file(REAL_PATH "${abs}" abs)
            muse_cpp_style_applies("${abs}" applies)
            if(applies)
                muse_cpp_format("${abs}" was_changed)
                if(was_changed)
                    list(APPEND formatted "${abs}")
                endif()
            endif()
        endforeach()
    endforeach()

    if(blocked)
        list(JOIN blocked "\n  " blocked_text)
        message(FATAL_ERROR
            "muse hooks: commit refused. These staged C++ files are not formatted, and also have "
            "unstaged changes, so the hook did not stage them for you:\n  ${blocked_text}\n"
            "Format each with `cmake -P <framework>/tools/codestyle/format_file.cmake <file>` "
            "(<framework> is muse/ in an app), stage it with `git add`, and commit again.")
    endif()
    if(restaged)
        list(JOIN restaged "\n  " restaged_text)
        message(STATUS "muse hooks: formatted and staged again:\n  ${restaged_text}")
    endif()
    if(formatted)
        list(JOIN formatted "\n  " formatted_text)
        message(STATUS "muse hooks: formatted in the working tree:\n  ${formatted_text}")
    endif()
endfunction()

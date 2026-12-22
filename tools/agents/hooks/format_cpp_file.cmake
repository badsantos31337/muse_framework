# Hook handler, run by dispatch.cmake after an Edit, Write or MultiEdit tool
# call: formats the changed C++ file with tools/codestyle/format_file.cmake.
#
# Formats .h/.hpp/.cpp files in the framework's tree and, in an app, in its
# src/: the apps' CI checks src/ with the framework's uncrustify config too.
# Other files (other submodules such as muse_deps, Audacity's au3/, files
# outside the project) and files under a directory marked with .untidy are
# skipped, as in format_dir.cmake.

function(muse_hook_format_cpp_file)
    string(JSON file_path ERROR_VARIABLE json_error GET "${HOOK_INPUT}" tool_input file_path)
    if(json_error)
        message(FATAL_ERROR "format_cpp_file: no tool_input.file_path in the hook input: ${json_error}")
    endif()

    get_filename_component(file_ext "${file_path}" LAST_EXT)
    string(TOLOWER "${file_ext}" file_ext)
    if(NOT file_ext MATCHES "^\\.(h|hpp|cpp)$")
        return()
    endif()

    muse_hook_normalize_path(file_path)
    cmake_path(ABSOLUTE_PATH file_path BASE_DIRECTORY "${PROJECT_DIR}" NORMALIZE)
    if(NOT EXISTS "${file_path}")
        return()
    endif()
    file(REAL_PATH "${file_path}" file_path)

    # Find the styled root the file is under
    if(MF_ROOT STREQUAL PROJECT_DIR)
        set(styled_roots "${MF_ROOT}")
    else()
        set(styled_roots "${PROJECT_DIR}/src" "${MF_ROOT}")
    endif()
    set(cmp_file "${file_path}")
    if(WIN32)
        string(TOLOWER "${cmp_file}" cmp_file)
    endif()
    set(style_root "")
    foreach(root ${styled_roots})
        set(cmp_root "${root}")
        if(WIN32)
            string(TOLOWER "${cmp_root}" cmp_root)
        endif()
        cmake_path(IS_PREFIX cmp_root "${cmp_file}" NORMALIZE is_under)
        if(is_under)
            set(style_root "${root}")
            break()
        endif()
    endforeach()
    if(NOT style_root)
        return()
    endif()

    # Skip directories marked with .untidy
    cmake_path(GET file_path PARENT_PATH dir)
    while(TRUE)
        if(EXISTS "${dir}/.untidy")
            return()
        endif()
        if(dir STREQUAL style_root)
            break()
        endif()
        cmake_path(GET dir PARENT_PATH parent)
        if(parent STREQUAL dir)
            break()
        endif()
        set(dir "${parent}")
    endwhile()

    # Run from the framework root: format_file.cmake fetches uncrustify into
    # ./_deps, which the framework's .gitignore covers
    execute_process(
        COMMAND "${CMAKE_COMMAND}" -P "${MF_ROOT}/tools/codestyle/format_file.cmake" "${file_path}"
        WORKING_DIRECTORY "${MF_ROOT}"
        RESULT_VARIABLE format_result
        OUTPUT_VARIABLE format_output
        ERROR_VARIABLE format_output
    )
    if(NOT format_result EQUAL 0)
        message(FATAL_ERROR
            "format_cpp_file: formatting ${file_path} failed (${format_result}). "
            "Is uncrustify available from muse_deps? Output:\n${format_output}")
    endif()
endfunction()

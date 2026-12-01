cmake_minimum_required(VERSION 3.24)

if(NOT DEFINED PRESET OR PRESET STREQUAL "")
    message(FATAL_ERROR "Select a CMake configure preset before running STM32: Init project.")
endif()

file(REAL_PATH "${CMAKE_CURRENT_LIST_DIR}/.." project_dir)
set(git_dir "${project_dir}/.git")
set(backup "${project_dir}.git-base-backup")
if(NOT IS_DIRECTORY "${git_dir}" OR IS_SYMLINK "${git_dir}" OR
   EXISTS "${git_dir}/worktrees" OR EXISTS "${git_dir}/modules")
    message(FATAL_ERROR "Run STM32: Init project in a standalone clone of stm32_cmake_base.")
endif()
if(EXISTS "${backup}" OR IS_SYMLINK "${backup}")
    message(FATAL_ERROR "Git backup already exists: ${backup}")
endif()

find_package(Git REQUIRED)
execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${project_dir}" remote
    OUTPUT_VARIABLE remotes OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${project_dir}" config --local --get-all remote.origin.url
    OUTPUT_VARIABLE origin OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE origin_result)
if(NOT origin_result STREQUAL "0" OR NOT remotes STREQUAL "origin" OR
   NOT origin MATCHES "^(https://github[.]com/|git@github[.]com:|ssh://git@github[.]com/)vsm-stm/stm32_cmake_base([.]git)?/?$")
    message(FATAL_ERROR "STM32: Init project requires a clone whose only remote is stm32_cmake_base.")
endif()

execute_process(COMMAND "${CMAKE_COMMAND}" --preset "${PRESET}"
    WORKING_DIRECTORY "${project_dir}" COMMAND_ERROR_IS_FATAL ANY)

# Prepare the new Git metadata before moving the original repository.
string(RANDOM LENGTH 12 ALPHABET "0123456789abcdef" stage_id)
set(stage "${project_dir}/.stm32-git-init-${stage_id}")
if(EXISTS "${stage}" OR IS_SYMLINK "${stage}")
    message(FATAL_ERROR "Temporary Git directory already exists: ${stage}")
endif()
execute_process(COMMAND "${GIT_EXECUTABLE}" init --quiet --initial-branch=main "${stage}"
    RESULT_VARIABLE init_result)
file(REAL_PATH "${stage}" stage_path)
if(NOT stage_path STREQUAL stage)
    message(FATAL_ERROR "Unexpected temporary Git path: ${stage_path}")
endif()
if(NOT init_result STREQUAL "0")
    file(REMOVE_RECURSE "${stage_path}")
    message(FATAL_ERROR "Could not initialize the new Git repository: ${init_result}")
endif()

file(RENAME "${git_dir}" "${backup}" RESULT backup_result NO_REPLACE)
if(NOT backup_result STREQUAL "0")
    file(REMOVE_RECURSE "${stage_path}")
    message(FATAL_ERROR "Could not move the original .git to ${backup}: ${backup_result}")
endif()

file(RENAME "${stage}/.git" "${git_dir}" RESULT install_result NO_REPLACE)
if(NOT install_result STREQUAL "0")
    file(RENAME "${backup}" "${git_dir}" RESULT restore_result NO_REPLACE)
    file(REMOVE_RECURSE "${stage_path}")
    if(NOT restore_result STREQUAL "0")
        message(FATAL_ERROR "Could not install or restore .git. The original repository is in ${backup}.")
    endif()
    message(FATAL_ERROR "Could not install the new Git repository: ${install_result}")
endif()
file(REMOVE_RECURSE "${stage_path}")

message(STATUS "Started a new Git repository on main.")
message(STATUS "Original Git repository: ${backup}")

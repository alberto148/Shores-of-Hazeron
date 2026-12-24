# Portions copyright (c) 2026 OpenShores
# Adapted from https://github.com/Open-Shores/OpenShoresMain (063e763) to this
# repository's original folder layout. See LICENSE.
#
# Builds the servers and the game clients for Linux. The tools still use the qmake
# Makefiles.
cmake_minimum_required(VERSION 3.21)

project(ShoresOfHazeron VERSION 7.0 LANGUAGES CXX)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(CMAKE_CXX_STANDARD 11)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/archive")
set(CMAKE_BUILD_RPATH_USE_ORIGIN ON)
set(CMAKE_BUILD_RPATH "$ORIGIN/../lib")

# docker/Dockerfile turns this off: its build context has no client source.
option(AU_BUILD_CLIENTS "Build the game clients" ON)

# augl/auglsl.h includes the header that the qmake Makefiles generate in .r
# (release) or .d (debug).
set(AU_OPENGL_VERSION "32" CACHE STRING "OpenGL shader version: 32, 33, or 41")
foreach(folder .r .d)
    configure_file(cmake/templates/AuGLVer.h.in
        "${CMAKE_BINARY_DIR}/generated/${folder}/AuGLVer.h" @ONLY)
endforeach()

include(cmake/Dependencies.cmake)
include(cmake/AuTargets.cmake)

add_library(AuBuildSettings INTERFACE)
target_include_directories(AuBuildSettings INTERFACE "${CMAKE_BINARY_DIR}/generated")
# The clients include "../../linuxPlatform.h", a copy kept beside the checkout.
# Without one, this folder makes that path find the repository's own file.
target_include_directories(AuBuildSettings INTERFACE "${CMAKE_SOURCE_DIR}/cmake/templates")

add_library(AuQt INTERFACE)
target_link_libraries(AuQt INTERFACE
    Qt5::Core Qt5::Gui Qt5::Network Qt5::OpenGL Qt5::Sql Qt5::Widgets)

add_library(AuPlatform INTERFACE)
target_link_libraries(AuPlatform INTERFACE
    SDL2::SDL2 OpenAL::OpenAL OpenGL::GL OpenGL::GLU)

# Resources
foreach(n RANGE 1 6)
    au_add_static_library(AuAtomR${n} "${CMAKE_SOURCE_DIR}/auatomr${n}")
    list(APPEND atom_parts AuAtomR${n})
endforeach()
foreach(n RANGE 0 7)
    au_add_static_library(AuBodyParts${n} "${CMAKE_SOURCE_DIR}/aubodyparts${n}")
    list(APPEND body_parts AuBodyParts${n})
endforeach()
foreach(n RANGE 1 10)
    au_add_static_library(AuModel${n} "${CMAKE_SOURCE_DIR}/aumodel${n}")
    list(APPEND model_parts AuModel${n})
endforeach()
au_add_static_library(AuPowerArmor "${CMAKE_SOURCE_DIR}/aupowerarmor")

au_add_shared_library(AuAtomRes "${CMAKE_SOURCE_DIR}/auatomres" DEFINE AUATOMRES)
target_link_libraries(AuAtomRes PRIVATE ${atom_parts})
au_add_shared_library(AuBodyPartsRes "${CMAKE_SOURCE_DIR}/aubodypartsres" DEFINE AUBODYPARTSRES)
target_link_libraries(AuBodyPartsRes PRIVATE ${body_parts} AuPowerArmor)
au_add_shared_library(AuModelRes "${CMAKE_SOURCE_DIR}/aumodelres" DEFINE AUMODELRES)
target_link_libraries(AuModelRes PRIVATE ${model_parts})
au_add_shared_library(AuStoryRes "${CMAKE_SOURCE_DIR}/austoryres" DEFINE AUSTORYRES)

# Libraries
au_add_static_library(AuUtil "${CMAKE_SOURCE_DIR}/auutil" DEFINE AUUTIL)
target_include_directories(AuUtil PRIVATE auloginserver aumailserver)

au_add_static_library(AuMath "${CMAKE_SOURCE_DIR}/aumath" DEFINE AUMATH)
target_link_libraries(AuMath PUBLIC AuUtil)

au_add_static_library(AuGL "${CMAKE_SOURCE_DIR}/augl" DEFINE AUGL)
target_link_libraries(AuGL PUBLIC AuUtil AuMath)

au_add_static_library(AuGlobal "${CMAKE_SOURCE_DIR}/auglobal" DEFINE AUGLOBAL)
target_link_libraries(AuGlobal PUBLIC AuUtil AuMath AuGL OpenAL::OpenAL)
target_include_directories(AuGlobal PRIVATE auloginserver aumailserver)

au_add_static_library(AuData "${CMAKE_SOURCE_DIR}/audata" DEFINE AUDATA)
target_link_libraries(AuData PUBLIC AuGlobal AuUtil AuMath AuGL)

au_add_static_library(AuAtom "${CMAKE_SOURCE_DIR}/auatom" DEFINE AUATOM)
target_link_libraries(AuAtom PUBLIC
    AuGlobal AuData AuUtil AuMath AuGL AuStoryRes SDL2::SDL2)

au_add_static_library(AuLoginClient "${CMAKE_SOURCE_DIR}/auloginclient" DEFINE AULOGINCLIENT)
target_link_libraries(AuLoginClient PUBLIC AuData AuGlobal AuUtil AuMath AuGL)
target_include_directories(AuLoginClient PRIVATE auloginserver)

au_add_static_library(AuMail "${CMAKE_SOURCE_DIR}/aumail" DEFINE AUMAIL)
target_link_libraries(AuMail PUBLIC AuGlobal AuUtil AuMath AuGL AuLoginClient)
target_include_directories(AuMail PRIVATE aumailserver)

# Servers
au_add_executable(AuLoginServer "${CMAKE_SOURCE_DIR}/auloginserver")
target_link_libraries(AuLoginServer PRIVATE AuData AuGlobal AuUtil AuGL AuMath)
target_include_directories(AuLoginServer PRIVATE aumailserver)

au_add_executable(AuMailServer "${CMAKE_SOURCE_DIR}/aumailserver")
target_link_libraries(AuMailServer PRIVATE AuGlobal AuUtil AuGL AuMath)

au_add_executable(AuSceneServer "${CMAKE_SOURCE_DIR}/ausceneserver")
target_link_libraries(AuSceneServer PRIVATE
    AuAtom AuData AuGlobal AuUtil AuGL AuMath AuLoginClient AuMail
    AuAtomRes AuModelRes AuBodyPartsRes AuStoryRes)
target_include_directories(AuSceneServer PRIVATE auloginserver)

# Logs in the way the game client does. Used by compose.yaml and CI.
au_add_executable(AuLoginTest "${CMAKE_SOURCE_DIR}/tests/login")
target_link_libraries(AuLoginTest PRIVATE AuLoginClient AuData AuGlobal AuUtil AuGL AuMath)

add_custom_target(servers DEPENDS AuLoginServer AuMailServer AuSceneServer)

if(AU_BUILD_CLIENTS)
    include(cmake/Clients.cmake)
endif()

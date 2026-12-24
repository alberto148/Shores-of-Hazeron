# Portions copyright (c) 2026 OpenShores
# Adapted from https://github.com/Open-Shores/OpenShoresMain (063e763) to this
# repository's original folder layout. See LICENSE.

# Resources
au_add_static_library(AuClientRes1 "${CMAKE_SOURCE_DIR}/auclientres1")
au_add_shared_library(AuClientRes "${CMAKE_SOURCE_DIR}/auclientres" DEFINE AUCLIENTRES)
target_link_libraries(AuClientRes PRIVATE AuClientRes1)
au_add_shared_library(AuClientMailRes "${CMAKE_SOURCE_DIR}/auclientmailres" DEFINE AUCLIENTMAILRES)
foreach(n RANGE 1 5)
    au_add_static_library(AuScTex${n} "${CMAKE_SOURCE_DIR}/ausctex${n}")
    list(APPEND texture_parts AuScTex${n})
endforeach()
au_add_static_library(AuShipTex0 "${CMAKE_SOURCE_DIR}/aushiptex0")
au_add_shared_library(AuTexture "${CMAKE_SOURCE_DIR}/autexture" DEFINE AUTEXTURE)
target_link_libraries(AuTexture PRIVATE ${texture_parts} AuShipTex0)

# Libraries
au_add_static_library(AuClient "${CMAKE_SOURCE_DIR}/auclient" DEFINE AUCLIENT)
target_link_libraries(AuClient PUBLIC
    AuMail AuUtil AuMath AuGlobal AuGL AuData AuAtom AuLoginClient)
target_include_directories(AuClient PRIVATE ausceneserver)

au_add_static_library(AuDesigner "${CMAKE_SOURCE_DIR}/audesigner" DEFINE AUDESIGNER)
target_link_libraries(AuDesigner PUBLIC
    AuUtil AuMath AuGlobal AuGL AuData AuAtom AuLoginClient AuMail AuClient SDL2::SDL2)
target_include_directories(AuDesigner PRIVATE ausceneserver)

# Programs
au_add_executable(AuSceneClient "${CMAKE_SOURCE_DIR}/ausceneclient")
target_link_libraries(AuSceneClient PRIVATE
    AuClientRes AuDesigner AuClient AuAtom AuData AuLoginClient AuMail AuGlobal
    AuUtil AuMath AuGL AuAtomRes AuModelRes AuBodyPartsRes AuTexture
    AuClientMailRes AuStoryRes)

au_add_executable(AuChatClient "${CMAKE_SOURCE_DIR}/auchatclient")
target_link_libraries(AuChatClient PRIVATE
    AuClientRes AuClient AuAtom AuData AuLoginClient AuMail AuGlobal AuUtil
    AuMath AuGL AuAtomRes AuBodyPartsRes AuModelRes AuTexture AuClientMailRes
    AuStoryRes)
target_include_directories(AuChatClient PRIVATE ausceneserver)

au_add_executable(AuMailClient "${CMAKE_SOURCE_DIR}/aumailclient")
target_link_libraries(AuMailClient PRIVATE
    AuClientMailRes AuData AuGlobal AuUtil AuGL AuMath AuLoginClient AuMail)

add_custom_target(clients DEPENDS AuSceneClient AuChatClient AuMailClient)

# Sound archive
au_add_executable(hashpack "${CMAKE_SOURCE_DIR}/hashpack")
file(GLOB sounds CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/auglobal/sfx/*.wav")
set(sound_archive "${CMAKE_BINARY_DIR}/generated/sfx.har")
add_custom_command(OUTPUT "${sound_archive}"
    COMMAND hashpack -c "${sound_archive}" "*.wav"
    DEPENDS hashpack ${sounds}
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/auglobal/sfx"
    COMMENT "Packing the sounds"
    VERBATIM)

# The clients read these from the folder of the program.
set(client_bin "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
file(GLOB textures CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/autexture/data/*.png")
file(GLOB buildings CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/Blueprints/Buildings/*.SoH")
file(GLOB spacecraft CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/Blueprints/Spacecraft/*.SoH")
set(client_data_stamp "${CMAKE_BINARY_DIR}/generated/client-data.stamp")
add_custom_command(OUTPUT "${client_data_stamp}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory
        "${client_bin}/tex" "${client_bin}/Blueprints/Buildings" "${client_bin}/Blueprints/Spacecraft"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
        "${CMAKE_SOURCE_DIR}/GD" "${sound_archive}" "${client_bin}"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different ${textures} "${client_bin}/tex"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different ${buildings} "${client_bin}/Blueprints/Buildings"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different ${spacecraft} "${client_bin}/Blueprints/Spacecraft"
    COMMAND "${CMAKE_COMMAND}" -E touch "${client_data_stamp}"
    DEPENDS "${CMAKE_SOURCE_DIR}/GD" "${sound_archive}" ${textures} ${buildings} ${spacecraft}
    COMMENT "Copying the client's data files"
    VERBATIM)
add_custom_target(AuClientData DEPENDS "${client_data_stamp}")
foreach(client AuSceneClient AuChatClient)
    add_dependencies(${client} AuClientData)
endforeach()

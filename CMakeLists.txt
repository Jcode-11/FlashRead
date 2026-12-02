cmake_minimum_required(VERSION 3.24)

project(FlashRead
    VERSION 0.1.0
    DESCRIPTION "A fast native Markdown viewer"
    LANGUAGES C CXX
)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 6.6 REQUIRED COMPONENTS Quick QuickDialogs2 Svg Network)

include(FetchContent)
set(BUILD_MD2HTML_EXECUTABLE OFF CACHE BOOL "" FORCE)
FetchContent_Declare(md4c
    GIT_REPOSITORY https://github.com/mity/md4c.git
    GIT_TAG 472c417005c2c71b8617de4f7b8d6b30411d78f4
    GIT_SHALLOW TRUE
)
FetchContent_MakeAvailable(md4c)

qt_standard_project_setup(REQUIRES 6.6)
qt_policy(SET QTP0004 NEW)

include_directories(3rdparty/webview2/build/native/include)

set(DIAGRAM_SOURCES
    src/diagram/DiagramTypes.h
    src/diagram/FlowchartParser.h
    src/diagram/FlowchartParser.cpp
    src/diagram/FlowchartLayout.h
    src/diagram/FlowchartLayout.cpp
    src/diagram/SequenceDiagramParser.h
    src/diagram/SequenceDiagramParser.cpp
    src/diagram/DiagramRenderer.h
    src/diagram/DiagramRenderer.cpp
    src/diagram/DiagramImageProvider.h
    src/diagram/DiagramImageProvider.cpp
)

set(SYNTAX_SOURCES
    src/syntax/SyntaxHighlighter.h
    src/syntax/SyntaxHighlighter.cpp
)

set(WEBVIEW_SOURCES
    src/webview/MarkdownWebViewItem.h
    src/webview/MarkdownWebViewItem.cpp
    src/webview/WebViewCallback.h
)

set(PLATFORM_SOURCES "")
if(WIN32)
    set(PLATFORM_SOURCES resources/FlashRead.rc)
endif()

qt_add_executable(FlashRead
    src/DocumentController.cpp
    src/DocumentController.h
    src/MarkdownRenderer.cpp
    src/MarkdownRenderer.h
    src/WorkspaceController.cpp
    src/WorkspaceController.h
    src/main.cpp
    ${DIAGRAM_SOURCES}
    ${SYNTAX_SOURCES}
    ${WEBVIEW_SOURCES}
    ${PLATFORM_SOURCES}
    src/web/web_resources.qrc
)

qt_add_qml_module(FlashRead
    URI FlashRead
    VERSION 1.0
    QML_FILES
        qml/Main.qml
    RESOURCES
        resources/FlashRead.png
)

target_link_libraries(FlashRead PRIVATE Qt6::Quick Qt6::QuickDialogs2 Qt6::Svg Qt6::Network md4c-html shlwapi)

if(WIN32)
    add_custom_command(TARGET FlashRead POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
        "${CMAKE_CURRENT_SOURCE_DIR}/3rdparty/webview2/build/native/x64/WebView2Loader.dll"
        "$<TARGET_FILE_DIR:FlashRead>/WebView2Loader.dll"
    )
    install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/3rdparty/webview2/build/native/x64/WebView2Loader.dll"
        DESTINATION bin
    )
endif()

set_target_properties(FlashRead PROPERTIES
    WIN32_EXECUTABLE TRUE
    MACOSX_BUNDLE TRUE
    MACOSX_BUNDLE_GUI_IDENTIFIER "org.flashread.FlashRead"
    MACOSX_BUNDLE_BUNDLE_NAME "FlashRead"
    MACOSX_BUNDLE_BUNDLE_VERSION "${PROJECT_VERSION}"
    MACOSX_BUNDLE_SHORT_VERSION_STRING "${PROJECT_VERSION}"
)

if(APPLE)
    set_target_properties(FlashRead PROPERTIES
        MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/Info.plist.in"
    )
endif()

# Test runner
add_executable(test_diagram
    tests/test_diagram.cpp
    src/MarkdownRenderer.cpp
    src/MarkdownRenderer.h
    ${DIAGRAM_SOURCES}
    ${SYNTAX_SOURCES}
)
target_include_directories(test_diagram PRIVATE src 3rdparty/webview2/build/native/include)
target_link_libraries(test_diagram PRIVATE Qt6::Gui Qt6::Svg Qt6::Quick md4c-html)

# Icon generator tool
add_executable(generate_icon
    tools/generate_icon.cpp
)
target_link_libraries(generate_icon PRIVATE Qt6::Gui Qt6::Svg)

# Capture tool
add_executable(capture_tool
    tools/capture_tool.cpp
)
target_link_libraries(capture_tool PRIVATE Qt6::Gui user32)

include(GNUInstallDirs)
install(TARGETS FlashRead
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

qt_generate_deploy_qml_app_script(
    TARGET FlashRead
    OUTPUT_SCRIPT deploy_script
)
install(SCRIPT ${deploy_script})

cmake_minimum_required( VERSION 3.15 )

# macOS: Intel (x86_64) and Apple Silicon in one bundle, 10.15 like the FFGL SDK's own projects.
if( APPLE )
	set( CMAKE_OSX_ARCHITECTURES "x86_64;arm64" CACHE STRING "macOS architectures" )
	set( CMAKE_OSX_DEPLOYMENT_TARGET "10.15" CACHE STRING "Minimum macOS version" )
endif()
# Windows: link the C++ runtime statically so the DLL has no Visual C++ redistributable dependency.
if( MSVC )
	set( CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>" )
endif()

project( MultiFX VERSION 1.0 LANGUAGES CXX )
set( CMAKE_CXX_STANDARD 17 )
set( CMAKE_CXX_STANDARD_REQUIRED ON )

# --- FFGL SDK ------------------------------------------------------------------------------------------------
# Point FFGL_SDK_DIR at a checkout of https://github.com/resolume/ffgl, or leave it empty to download the pinned commit.
set( FFGL_SDK_DIR "" CACHE PATH "Path to the Resolume FFGL SDK checkout (downloaded automatically when empty)" )
if( NOT FFGL_SDK_DIR )
	include( FetchContent )
	FetchContent_Declare( ffgl
		GIT_REPOSITORY https://github.com/resolume/ffgl.git
		GIT_TAG        5b6e07840277df9ec35a228b9eb067636316350f
		SOURCE_SUBDIR  cmake  # no CMakeLists.txt there: we only want the sources, not the SDK's own build
	)
	FetchContent_MakeAvailable( ffgl )
	set( FFGL_SDK_DIR "${ffgl_SOURCE_DIR}" )
endif()
if( NOT EXISTS "${FFGL_SDK_DIR}/source/lib/FFGLSDK.h" )
	message( FATAL_ERROR "FFGL_SDK_DIR (${FFGL_SDK_DIR}) does not look like the FFGL SDK: source/lib/FFGLSDK.h is missing" )
endif()

# --- shaders embedded into the binary ------------------------------------------------------------------------------
include( cmake/EmbedShaders.cmake )
set( GENERATED_DIR "${CMAKE_CURRENT_BINARY_DIR}/generated" )
file( MAKE_DIRECTORY "${GENERATED_DIR}" )
embed_shaders( "${GENERATED_DIR}/ShaderData.inc" "${CMAKE_CURRENT_SOURCE_DIR}/shaders" )

# --- the plugin ---------------------------------------------------------------------------------------------------------
add_library( MultiFX MODULE
	src/MultiFX.cpp
	src/MultiFX.h
	src/ShaderData.cpp
	src/ShaderData.h
	"${FFGL_SDK_DIR}/source/lib/FFGLSDK.cpp"
)
target_include_directories( MultiFX PRIVATE
	src
	"${GENERATED_DIR}"
	"${FFGL_SDK_DIR}/source/lib"
)
set_target_properties( MultiFX PROPERTIES
	PREFIX ""
	LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/out"
	RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/out"
)

if( WIN32 )
	# The SDK ships GLEW 2.1.0 (static, x64) for exactly this purpose.
	target_include_directories( MultiFX PRIVATE "${FFGL_SDK_DIR}/deps/glew-2.1.0/include" )
	target_compile_definitions( MultiFX PRIVATE GLEW_STATIC NOMINMAX _CRT_SECURE_NO_WARNINGS )
	target_link_libraries( MultiFX PRIVATE
		"${FFGL_SDK_DIR}/deps/glew-2.1.0/lib/Release/x64/glew32s.lib"
		opengl32
	)
	target_compile_options( MultiFX PRIVATE /utf-8 /W3 )
elseif( APPLE )
	find_library( OPENGL_FRAMEWORK OpenGL REQUIRED )
	find_library( CARBON_FRAMEWORK Carbon REQUIRED )
	find_library( APPKIT_FRAMEWORK AppKit REQUIRED )
	target_link_libraries( MultiFX PRIVATE ${OPENGL_FRAMEWORK} ${CARBON_FRAMEWORK} ${APPKIT_FRAMEWORK} )
	target_compile_definitions( MultiFX PRIVATE GL_SILENCE_DEPRECATION )
	set_target_properties( MultiFX PROPERTIES
		BUNDLE TRUE
		BUNDLE_EXTENSION "bundle"
		MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/cmake/Info.plist.in"
		MACOSX_BUNDLE_GUI_IDENTIFIER "com.multifx.ffgl"
		MACOSX_BUNDLE_BUNDLE_NAME "MultiFX"
	)
else()
	# Linux is not a Resolume target; this branch only exists so the sources can be compile-checked there.
	find_package( GLEW REQUIRED )
	target_link_libraries( MultiFX PRIVATE GLEW::GLEW )
endif()

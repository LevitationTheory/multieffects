#pragma once
#include <string>

// The .glsl files in shaders/ are embedded into the plugin binary at build time (see cmake/EmbedShaders.cmake).
namespace shaders
{
// Returns the source of an embedded shader by file name (e.g. "prelude.glsl"), or an empty string if unknown.
std::string Get( const char* name );
}

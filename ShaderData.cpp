#include "ShaderData.h"
#include <cstring>

namespace
{
struct Entry
{
	const char* name;
	const char* data;  // NUL terminated
};

// Generated at configure time: one byte array per shader plus the table below.
#include "ShaderData.inc"
}  // namespace

namespace shaders
{
std::string Get( const char* name )
{
	for( const Entry& e : kEntries )
	{
		if( std::strcmp( e.name, name ) == 0 )
			return std::string( e.data );
	}
	return std::string();
}
}  // namespace shaders

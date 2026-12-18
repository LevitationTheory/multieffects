#include "MultiFX.h"
#include "ShaderData.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>

using namespace ffglex;

namespace
{
enum ParamID : FFUInt32
{
	P_EFFECT,
	P_MIX,
	P_AMOUNT,
	P_SCALE,
	P_SPEED,
	P_DETAIL,
	P_ANGLE,
	P_HUE,
	P_COLOR,
	P_FLOW,
	P_REFRESH,
	P_COUNT
};

const char* const kEffectNames[ MultiFX::kNumEffects ] = {
	"Depth",   "Flow Melt", "Optical Flow", "Displace", "Pixel", "Edge",   "Normals", "Echo",  "Quadtree",
	"Modulo",  "Hatch",     "Psy",          "ASCII",    "Glass Map", "Color", "Sort",    "Mosh", "Dither",
	"Glitch",  "CA",        "Trace",        "Prism",    "Flux",  "Flow Grid", "Lines"
};

// Shader file for each effect, in dropdown order (the files are embedded from shaders/).
const char* const kEffectFiles[ MultiFX::kNumEffects ] = {
	"fx00_depth.glsl",    "fx01_flowmelt.glsl", "fx02_opticalflow.glsl", "fx03_displace.glsl", "fx04_pixel.glsl",
	"fx05_edge.glsl",     "fx06_normals.glsl",  "fx07_echo.glsl",        "fx08_quadtree.glsl", "fx09_modulo.glsl",
	"fx10_hatch.glsl",    "fx11_psy.glsl",      "fx12_ascii.glsl",       "fx13_glassmap.glsl", "fx14_color.glsl",
	"fx15_sort.glsl",     "fx16_mosh.glsl",     "fx17_dither.glsl",      "fx18_glitch.glsl",   "fx19_ca.glsl",
	"fx20_trace.glsl",    "fx21_prism.glsl",    "fx22_flux.glsl",        "fx23_flowgrid.glsl", "fx24_lines.glsl"
};

// Effects that read the optical flow texture: Flow Melt, Optical Flow, Mosh, Flux, Flow Grid.
bool NeedsFlow( int effect )
{
	return effect == 1 || effect == 2 || effect == 16 || effect == 22 || effect == 23;
}

// OpenGL 4.1 core is the highest version macOS offers, so that is what every shader is written against.
const char* const kGLSLVersion = "#version 410 core\n";
}  // namespace

static CFFGLPluginInfo PluginInfo(
	PluginFactory< MultiFX >,  // Create method
	"MFX1",                    // Plugin unique ID of maximum length 4.
	"MultiFX",                 // Plugin name
	2,                         // API major version number
	1,                         // API minor version number
	1,                         // Plugin major version number
	0,                         // Plugin minor version number
	FF_EFFECT,                 // Plugin type
	"25 effects in one plugin: depth, flow melt, optical flow, displace, pixel, edge, normals, echo, quadtree, modulo, "
	"hatch, psy, ascii, glass map, color, sort, mosh, dither, glitch, CA, trace, prism, flux, flow grid, lines",
	"MultiFX for Resolume"     // About
);

// ---------------------------------------------------------------------------------------------------------------------
// RenderTarget
// ---------------------------------------------------------------------------------------------------------------------
bool MultiFX::RenderTarget::Create( GLsizei width, GLsizei height, int attachments )
{
	Destroy();
	w     = width;
	h     = height;
	count = attachments;

	GLint prevFbo = 0;
	glGetIntegerv( GL_FRAMEBUFFER_BINDING, &prevFbo );

	glGenFramebuffers( 1, &fbo );
	glBindFramebuffer( GL_FRAMEBUFFER, fbo );
	for( int i = 0; i < count; i++ )
	{
		glGenTextures( 1, &tex[ i ] );
		Scoped2DTextureBinding binding( tex[ i ] );
		glTexImage2D( GL_TEXTURE_2D, 0, GL_RGBA16F, w, h, 0, GL_RGBA, GL_HALF_FLOAT, NULL );
		glTexParameteri( GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR );
		glTexParameteri( GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR );
		glTexParameteri( GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE );
		glTexParameteri( GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE );
		glFramebufferTexture2D( GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0 + i, GL_TEXTURE_2D, tex[ i ], 0 );
	}
	const GLenum buffers[ 2 ] = { GL_COLOR_ATTACHMENT0, GL_COLOR_ATTACHMENT1 };
	glDrawBuffers( count, buffers );

	const bool ok = glCheckFramebufferStatus( GL_FRAMEBUFFER ) == GL_FRAMEBUFFER_COMPLETE;
	if( ok )
	{
		glClearColor( 0.0f, 0.0f, 0.0f, 0.0f );
		glClear( GL_COLOR_BUFFER_BIT );
	}
	glBindFramebuffer( GL_FRAMEBUFFER, prevFbo );
	if( !ok )
		Destroy();
	return ok;
}

void MultiFX::RenderTarget::Destroy()
{
	if( fbo )
		glDeleteFramebuffers( 1, &fbo );
	for( int i = 0; i < 2; i++ )
	{
		if( tex[ i ] )
			glDeleteTextures( 1, &tex[ i ] );
		tex[ i ] = 0;
	}
	fbo   = 0;
	w = h = 0;
	count = 0;
}

void MultiFX::RenderTarget::Clear()
{
	if( !fbo )
		return;
	GLint prevFbo = 0;
	glGetIntegerv( GL_FRAMEBUFFER_BINDING, &prevFbo );
	glBindFramebuffer( GL_FRAMEBUFFER, fbo );
	glClearColor( 0.0f, 0.0f, 0.0f, 0.0f );
	glClear( GL_COLOR_BUFFER_BIT );
	glBindFramebuffer( GL_FRAMEBUFFER, prevFbo );
}

// ---------------------------------------------------------------------------------------------------------------------
// Plugin
// ---------------------------------------------------------------------------------------------------------------------
MultiFX::MultiFX() :
	refreshPulse( false ),
	width( 0 ),
	height( 0 ),
	ci( 0 ),
	fw( 0 ),
	xw( 0 ),
	activeEffect( -1 ),
	firstFrame( true ),
	needSeed( true ),
	flowWasComputed( false ),
	phase( 0.0 ),
	haveLastTime( false )
{
	for( float& p : params )
		p = 0.0f;
	params[ P_EFFECT ]  = 0.0f;
	params[ P_MIX ]     = 1.0f;
	params[ P_AMOUNT ]  = 0.5f;
	params[ P_SCALE ]   = 0.5f;
	params[ P_SPEED ]   = 0.25f;
	params[ P_DETAIL ]  = 0.5f;
	params[ P_ANGLE ]   = 0.0f;
	params[ P_HUE ]     = 0.0f;
	params[ P_COLOR ]   = 0.5f;
	params[ P_FLOW ]    = 0.5f;
	params[ P_REFRESH ] = 0.0f;

	SetMinInputs( 1 );
	SetMaxInputs( 1 );

	SetOptionParamInfo( P_EFFECT, "Effect", kNumEffects, 0.0f );
	for( int i = 0; i < kNumEffects; i++ )
		SetParamElementInfo( P_EFFECT, i, kEffectNames[ i ], (float)i );

	SetParamInfof( P_MIX, "Mix", FF_TYPE_STANDARD );
	SetParamInfof( P_AMOUNT, "Amount", FF_TYPE_STANDARD );
	SetParamInfof( P_SCALE, "Scale", FF_TYPE_STANDARD );
	SetParamInfof( P_SPEED, "Speed", FF_TYPE_STANDARD );
	SetParamInfof( P_DETAIL, "Detail", FF_TYPE_STANDARD );
	SetParamInfof( P_ANGLE, "Angle", FF_TYPE_STANDARD );
	SetParamInfof( P_HUE, "Hue", FF_TYPE_STANDARD );
	SetParamInfof( P_COLOR, "Color", FF_TYPE_STANDARD );
	SetParamInfof( P_FLOW, "Flow Gain", FF_TYPE_STANDARD );
	SetParamInfof( P_REFRESH, "Refresh", FF_TYPE_EVENT );

	FFGLLog::LogToHost( "Created MultiFX effect" );
}

MultiFX::~MultiFX()
{
}

FFResult MultiFX::InitGL( const FFGLViewportStruct* vp )
{
	const std::string vertex = std::string( kGLSLVersion ) + shaders::Get( "vertex.glsl" );
	const auto fragment      = [ & ]( const char* file ) { return std::string( kGLSLVersion ) + shaders::Get( file ); };

	if( !copyShader.Compile( vertex, fragment( "copy.frag.glsl" ) ) ||
	    !flowShader.Compile( vertex, fragment( "flow.frag.glsl" ) ) ||
	    !finalShader.Compile( vertex, fragment( "final.frag.glsl" ) ) )
	{
		FFGLLog::LogToHost( "MultiFX: failed to compile the core shaders" );
		DeInitGL();
		return FF_FAIL;
	}
	if( !quad.Initialise() )
	{
		DeInitGL();
		return FF_FAIL;
	}
	if( !CreateTargets( (GLsizei)vp->width, (GLsizei)vp->height ) )
	{
		FFGLLog::LogToHost( "MultiFX: failed to create render targets" );
		DeInitGL();
		return FF_FAIL;
	}

	firstFrame      = true;
	needSeed        = true;
	flowWasComputed = false;
	haveLastTime    = false;
	for( EffectProgram& e : effects )
	{
		e.tried  = false;
		e.usable = false;
	}

	// Use base-class init as success result so that it retains the viewport.
	return CFFGLPlugin::InitGL( vp );
}

FFResult MultiFX::DeInitGL()
{
	for( EffectProgram& e : effects )
	{
		e.shader.FreeGLResources();
		e.tried  = false;
		e.usable = false;
	}
	copyShader.FreeGLResources();
	flowShader.FreeGLResources();
	finalShader.FreeGLResources();
	quad.Release();
	DestroyTargets();
	return FF_SUCCESS;
}

bool MultiFX::CreateTargets( GLsizei w, GLsizei h )
{
	DestroyTargets();
	w = std::max< GLsizei >( w, 16 );
	h = std::max< GLsizei >( h, 16 );
	const GLsizei fwid = std::max< GLsizei >( w / 4, 32 );
	const GLsizei fhei = std::max< GLsizei >( h / 4, 32 );
	bool ok            = true;
	for( int i = 0; i < 2; i++ )
	{
		ok = ok && cur[ i ].Create( w, h, 1 );
		ok = ok && flow[ i ].Create( fwid, fhei, 1 );
		ok = ok && fx[ i ].Create( w, h, 2 );
	}
	if( !ok )
	{
		DestroyTargets();
		return false;
	}
	width        = w;
	height       = h;
	firstFrame   = true;
	needSeed     = true;
	flowWasComputed = false;
	return true;
}

void MultiFX::DestroyTargets()
{
	for( int i = 0; i < 2; i++ )
	{
		cur[ i ].Destroy();
		flow[ i ].Destroy();
		fx[ i ].Destroy();
	}
	width = height = 0;
}

MultiFX::EffectProgram& MultiFX::GetEffectProgram( int effect )
{
	EffectProgram& e = effects[ effect ];
	if( !e.tried )
	{
		e.tried = true;
		const std::string vertex   = std::string( kGLSLVersion ) + shaders::Get( "vertex.glsl" );
		const std::string fragment = std::string( kGLSLVersion ) + shaders::Get( "prelude.glsl" ) + "\n" +
		                             shaders::Get( kEffectFiles[ effect ] ) + "\n" + shaders::Get( "main.glsl" );
		e.usable = e.shader.Compile( vertex, fragment );
		if( !e.usable )
		{
			std::string msg = std::string( "MultiFX: effect '" ) + kEffectNames[ effect ] + "' failed to compile";
			FFGLLog::LogToHost( msg.c_str() );
		}
	}
	return e;
}

void MultiFX::BindTexture( int unit, GLuint tex ) const
{
	glActiveTexture( GL_TEXTURE0 + unit );
	glBindTexture( GL_TEXTURE_2D, tex );
}

void MultiFX::DrawTo( const RenderTarget* target, GLsizei w, GLsizei h, GLuint hostFbo )
{
	glBindFramebuffer( GL_FRAMEBUFFER, target ? target->fbo : hostFbo );
	glViewport( 0, 0, w, h );
	quad.Draw();
}

FFResult MultiFX::ProcessOpenGL( ProcessOpenGLStruct* pGL )
{
	if( pGL->numInputTextures < 1 || pGL->inputTextures[ 0 ] == NULL )
		return FF_FAIL;
	if( !copyShader.IsReady() || !flowShader.IsReady() || !finalShader.IsReady() )
		return FF_FAIL;

	// Remember what the host had bound so we can leave the context the way we found it.
	GLint hostFboInt = 0;
	glGetIntegerv( GL_FRAMEBUFFER_BINDING, &hostFboInt );
	const GLuint hostFbo = (GLuint)hostFboInt;
	GLint hostViewport[ 4 ];
	glGetIntegerv( GL_VIEWPORT, hostViewport );

	// The host may render at a different size than the one we were initialised with.
	if( hostViewport[ 2 ] != width || hostViewport[ 3 ] != height )
	{
		if( !CreateTargets( hostViewport[ 2 ], hostViewport[ 3 ] ) )
			return FF_FAIL;
	}

	// ---- timing ---------------------------------------------------------------------------------------------------
	const auto now = std::chrono::steady_clock::now();
	double dt      = 0.0;
	if( haveLastTime )
		dt = std::min( std::chrono::duration< double >( now - lastTime ).count(), 0.1 );
	lastTime     = now;
	haveLastTime = true;
	phase += dt * params[ P_SPEED ] * 4.0;
	if( phase > 100000.0 )
		phase -= 100000.0;

	// ---- effect selection ---------------------------------------------------------------------------------------
	const int effect = std::min( std::max( (int)std::lround( params[ P_EFFECT ] ), 0 ), kNumEffects - 1 );
	if( effect != activeEffect )
	{
		activeEffect = effect;
		needSeed     = true;
		for( int i = 0; i < 2; i++ )
			fx[ i ].Clear();
	}
	const float mix     = std::min( std::max( params[ P_MIX ], 0.0f ), 1.0f );
	const float seed    = ( needSeed || firstFrame ) ? 1.0f : 0.0f;
	const float refresh = refreshPulse ? 1.0f : 0.0f;
	refreshPulse        = false;

	glDisable( GL_BLEND );
	glDisable( GL_DEPTH_TEST );
	glActiveTexture( GL_TEXTURE0 );

	const GLsizei W = width, H = height;
	const FFGLTexCoords maxUV = GetMaxGLTexCoords( *pGL->inputTextures[ 0 ] );

	// ---- 1. copy the host input into our straight-alpha frame buffer ------------------------------------------------
	{
		ScopedShaderBinding binding( copyShader.GetGLID() );
		copyShader.Set( "InputTexture", 0 );
		copyShader.Set( "MaxUV", maxUV.s, maxUV.t );
		BindTexture( 0, pGL->inputTextures[ 0 ]->Handle );
		DrawTo( &cur[ ci ], W, H, hostFbo );
	}

	const bool wet = mix > 0.001f;
	EffectProgram* program = wet ? &GetEffectProgram( effect ) : nullptr;
	const bool runEffect   = wet && program->usable;

	// ---- 2. optical flow (only when the effect needs it) --------------------------------------------------------
	if( runEffect && NeedsFlow( effect ) )
	{
		const int prevFlow = 1 - fw;
		ScopedShaderBinding binding( flowShader.GetGLID() );
		flowShader.Set( "tCur", 0 );
		flowShader.Set( "tPrev", 1 );
		flowShader.Set( "tFlowPrev", 2 );
		flowShader.Set( "uRes", (float)W, (float)H );
		flowShader.Set( "uSeed", ( firstFrame || !flowWasComputed ) ? 1.0f : 0.0f );
		flowShader.Set( "MaxUV", 1.0f, 1.0f );
		BindTexture( 0, cur[ ci ].tex[ 0 ] );
		BindTexture( 1, cur[ 1 - ci ].tex[ 0 ] );
		BindTexture( 2, flow[ prevFlow ].tex[ 0 ] );
		DrawTo( &flow[ fw ], flow[ fw ].w, flow[ fw ].h, hostFbo );
		flowWasComputed = true;
	}
	else
	{
		flowWasComputed = false;
	}

	// ---- 3. the effect ------------------------------------------------------------------------------------------
	if( runEffect )
	{
		FFGLShader& shader = program->shader;
		ScopedShaderBinding binding( shader.GetGLID() );
		shader.Set( "tCur", 0 );
		shader.Set( "tPrev", 1 );
		shader.Set( "tFlow", 2 );
		shader.Set( "tFb", 3 );
		shader.Set( "tState", 4 );
		shader.Set( "MaxUV", 1.0f, 1.0f );
		shader.Set( "uRes", (float)W, (float)H );
		shader.Set( "uT", (float)phase );
		shader.Set( "uAmt", params[ P_AMOUNT ] );
		shader.Set( "uScale", params[ P_SCALE ] );
		shader.Set( "uDetail", params[ P_DETAIL ] );
		shader.Set( "uAngle", params[ P_ANGLE ] );
		shader.Set( "uHue", params[ P_HUE ] );
		shader.Set( "uColor", params[ P_COLOR ] );
		shader.Set( "uFlowGain", params[ P_FLOW ] );
		shader.Set( "uSeed", seed );
		shader.Set( "uRefresh", refresh );
		BindTexture( 0, cur[ ci ].tex[ 0 ] );
		BindTexture( 1, cur[ 1 - ci ].tex[ 0 ] );
		BindTexture( 2, flow[ fw ].tex[ 0 ] );
		BindTexture( 3, fx[ 1 - xw ].tex[ 0 ] );
		BindTexture( 4, fx[ 1 - xw ].tex[ 1 ] );
		DrawTo( &fx[ xw ], W, H, hostFbo );
		needSeed = false;
	}
	else if( !wet )
	{
		needSeed = true;  // effect is bypassed; start clean when it comes back
	}

	// ---- 4. final mix into the host framebuffer -----------------------------------------------------------------
	{
		ScopedShaderBinding binding( finalShader.GetGLID() );
		finalShader.Set( "tCur", 0 );
		finalShader.Set( "tFx", 1 );
		finalShader.Set( "uMix", runEffect ? mix : 0.0f );
		finalShader.Set( "MaxUV", 1.0f, 1.0f );
		BindTexture( 0, cur[ ci ].tex[ 0 ] );
		BindTexture( 1, runEffect ? fx[ xw ].tex[ 0 ] : cur[ ci ].tex[ 0 ] );
		DrawTo( nullptr, W, H, hostFbo );
	}

	// ---- leave the context in the state we found it -----------------------------------------------------------
	for( int unit = 4; unit >= 0; unit-- )
	{
		glActiveTexture( GL_TEXTURE0 + unit );
		glBindTexture( GL_TEXTURE_2D, 0 );
	}
	glActiveTexture( GL_TEXTURE0 );
	glBindFramebuffer( GL_FRAMEBUFFER, hostFbo );
	glViewport( hostViewport[ 0 ], hostViewport[ 1 ], hostViewport[ 2 ], hostViewport[ 3 ] );

	// ---- advance ping-pong indices ---------------------------------------------------------------------------
	ci = 1 - ci;
	if( flowWasComputed )
		fw = 1 - fw;
	if( runEffect )
		xw = 1 - xw;
	firstFrame = false;
	return FF_SUCCESS;
}

FFResult MultiFX::SetFloatParameter( unsigned int index, float value )
{
	if( index >= P_COUNT )
		return FF_FAIL;
	if( index == P_REFRESH )
	{
		if( value > 0.5f && params[ P_REFRESH ] <= 0.5f )
			refreshPulse = true;
	}
	params[ index ] = value;
	return FF_SUCCESS;
}

float MultiFX::GetFloatParameter( unsigned int index )
{
	if( index >= P_COUNT )
		return 0.0f;
	return params[ index ];
}

// Shared prelude for every effect shader.
// The host prepends the #version line (and, for the WebGL test harness, precision qualifiers).
#define PI 3.14159265359
#define TAU 6.28318530718

uniform sampler2D tCur;   // current input frame, straight (un-premultiplied) alpha
uniform sampler2D tPrev;  // previous input frame
uniform sampler2D tFlow;  // optical flow: xy = motion in uv units per frame (content moved by +xy)
uniform sampler2D tFb;    // this effect's own previous output (feedback)
uniform sampler2D tState; // this effect's own previous private state (second render target)

uniform vec2  uRes;       // render resolution in pixels
uniform float uT;         // animation phase, advanced by the Speed control
uniform float uAmt;       // Amount
uniform float uScale;     // Scale
uniform float uDetail;    // Detail
uniform float uAngle;     // Angle (0..1 = 0..360 degrees)
uniform float uHue;       // Hue
uniform float uColor;     // Color
uniform float uFlowGain;  // Flow Gain
uniform float uSeed;      // 1.0 for the first frame after an effect change / reset
uniform float uRefresh;   // 1.0 for one frame when Refresh is pressed

in vec2 uv;
layout( location = 0 ) out vec4 fragColor;
layout( location = 1 ) out vec4 fragState;

vec4 gState;  // effects may write private state here; it comes back next frame as tState

float asp() { return uRes.x / uRes.y; }
// Pixel-size controls are authored for a 720p frame; this keeps them looking the same at 1080p, 4K...
float pxs() { return max( uRes.y / 720.0, 0.5 ); }

vec4 C( vec2 p ) { return textureLod( tCur, p, 0.0 ); }
vec4 Pv( vec2 p ) { return textureLod( tPrev, p, 0.0 ); }
vec2 FL( vec2 p ) { return textureLod( tFlow, p, 0.0 ).xy; }
vec4 FB( vec2 p ) { return uSeed > 0.5 ? C( p ) : textureLod( tFb, p, 0.0 ); }
vec4 ST( vec2 p ) { return uSeed > 0.5 ? vec4( 0.0 ) : textureLod( tState, p, 0.0 ); }

float luma( vec3 c ) { return dot( c, vec3( 0.299, 0.587, 0.114 ) ); }

mat2 rot( float a )
{
	float c = cos( a ), s = sin( a );
	return mat2( c, s, -s, c );  // rot(a) * v rotates v counter-clockwise by a
}

vec3 hsv2rgb( vec3 c )
{
	vec3 p = abs( fract( c.xxx + vec3( 0.0, 2.0 / 3.0, 1.0 / 3.0 ) ) * 6.0 - 3.0 );
	return c.z * mix( vec3( 1.0 ), clamp( p - 1.0, 0.0, 1.0 ), c.y );
}

vec3 hueShift( vec3 c, float turns )
{
	float a = turns * TAU;
	float cs = cos( a ), sn = sin( a );
	const mat3 toYIQ = mat3( 0.299, 0.596, 0.211, 0.587, -0.274, -0.523, 0.114, -0.322, 0.312 );
	const mat3 toRGB = mat3( 1.0, 1.0, 1.0, 0.956, -0.272, -1.106, 0.621, -0.647, 1.703 );
	vec3 y = toYIQ * c;
	y.yz = mat2( cs, sn, -sn, cs ) * y.yz;
	return toRGB * y;
}

float hash21( vec2 p )
{
	p = fract( p * vec2( 123.34, 456.21 ) );
	p += dot( p, p + 45.32 );
	return fract( p.x * p.y );
}
vec2 hash22( vec2 p )
{
	float n = hash21( p );
	return vec2( n, hash21( p + n + 17.3 ) );
}
float vnoise( vec2 p )
{
	vec2 i = floor( p ), f = fract( p );
	f = f * f * ( 3.0 - 2.0 * f );
	return mix( mix( hash21( i ), hash21( i + vec2( 1.0, 0.0 ) ), f.x ),
	            mix( hash21( i + vec2( 0.0, 1.0 ) ), hash21( i + vec2( 1.0, 1.0 ) ), f.x ), f.y );
}
float fbm( vec2 p )
{
	float a = 0.5, s = 0.0;
	for( int i = 0; i < 5; i++ )
	{
		s += a * vnoise( p );
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return s;
}

// Mirrored coordinates so that warps never smear the clamped border.
vec2 mirrorUV( vec2 p ) { return 1.0 - abs( mod( p, 2.0 ) - 1.0 ); }

// Pseudo depth: soft luminance. Bright = near.
float depthOf( vec2 p )
{
	vec2 e = 2.0 * pxs() / uRes;
	float d = luma( C( p ).rgb ) * 0.4;
	d += 0.15 * ( luma( C( p + vec2( e.x, 0.0 ) ).rgb ) + luma( C( p - vec2( e.x, 0.0 ) ).rgb ) +
	              luma( C( p + vec2( 0.0, e.y ) ).rgb ) + luma( C( p - vec2( 0.0, e.y ) ).rgb ) );
	return d;
}

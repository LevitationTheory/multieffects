// Lucas-Kanade optical flow on luminance, evaluated at reduced resolution.
// Output xy = motion in uv units per frame (the content at uv moved there from uv - xy), z = confidence.
uniform sampler2D tCur;
uniform sampler2D tPrev;
uniform sampler2D tFlowPrev;
uniform vec2 uRes;      // full resolution of the frames
uniform float uSeed;    // 1.0 -> history is invalid, output zero flow

in vec2 uv;
layout( location = 0 ) out vec4 fragColor;

float L( sampler2D t, vec2 p ) { return dot( textureLod( t, p, 0.0 ).rgb, vec3( 0.299, 0.587, 0.114 ) ); }

void main()
{
	if( uSeed > 0.5 )
	{
		fragColor = vec4( 0.0 );
		return;
	}
	vec2 px = 1.0 / uRes;
	float s = max( uRes.y / 720.0, 0.5 );
	float G = 3.0 * s;        // gradient step in pixels
	float SP = 4.0 * s;       // spacing of the window taps in pixels
	float Sxx = 0.0, Sxy = 0.0, Syy = 0.0, Sxt = 0.0, Syt = 0.0;
	for( int j = -2; j <= 2; j++ )
	{
		for( int i = -2; i <= 2; i++ )
		{
			vec2 p = uv + vec2( float( i ), float( j ) ) * px * SP;
			float ix = ( L( tCur, p + vec2( px.x * G, 0.0 ) ) - L( tCur, p - vec2( px.x * G, 0.0 ) ) ) / ( 2.0 * G );
			float iy = ( L( tCur, p + vec2( 0.0, px.y * G ) ) - L( tCur, p - vec2( 0.0, px.y * G ) ) ) / ( 2.0 * G );
			float it = L( tCur, p ) - L( tPrev, p );
			Sxx += ix * ix;
			Sxy += ix * iy;
			Syy += iy * iy;
			Sxt += ix * it;
			Syt += iy * it;
		}
	}
	float det = Sxx * Syy - Sxy * Sxy;
	float tr = Sxx + Syy;
	float lmin = 0.5 * tr - sqrt( max( 0.25 * tr * tr - det, 0.0 ) );
	vec2 v = vec2( -( Syy * Sxt - Sxy * Syt ), Sxy * Sxt - Sxx * Syt ) / ( det + 1e-5 );
	float conf = smoothstep( 2e-5, 4e-4, lmin );
	v *= conf;
	float m = length( v );
	if( m > 14.0 )
		v *= 14.0 / m;
	vec2 f = v * px;
	vec4 old = textureLod( tFlowPrev, uv, 0.0 );
	f = mix( old.xy, f, 0.6 );  // temporal smoothing
	fragColor = vec4( f, conf, 1.0 );
}

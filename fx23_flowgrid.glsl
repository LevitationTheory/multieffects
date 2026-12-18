// FLOW GRID - a mesh that gets dragged by the video's motion, then springs back; it warps the picture too.
// Amount: how long the mesh stays deformed   Scale: grid density   Detail: how much picture shows in the cells
// Angle: grid rotation   Hue: line colour   Color: line thickness   Flow Gain: how hard motion drags the mesh
// The accumulated displacement lives in the effect's private state target.
vec4 effect( vec2 uv )
{
	vec2 px = 1.0 / uRes;
	vec2 f = vec2( 0.0 );
	for( int j = -1; j <= 1; j++ )
		for( int i = -1; i <= 1; i++ )
			f += FL( uv + vec2( float( i ), float( j ) ) * px * 14.0 );
	f /= 9.0;

	vec2 W = ST( uv ).xy;
	float gain = 2.0 + uFlowGain * 24.0;
	float fl = length( f * uRes ) / pxs();             // pixels per frame at 720p
	f *= smoothstep( 0.15, 0.6, fl );                  // ignore sensor-like noise
	W = ( W + f * gain ) * ( 0.85 + 0.13 * uAmt );
	float wl = length( W );
	if( wl > 0.12 )
		W *= 0.12 / wl;
	gState = vec4( W, 0.0, 1.0 );

	vec2 A = vec2( asp(), 1.0 );
	vec2 q = uv - W;
	float cells = 5.0 + uScale * 26.0;
	vec2 g = rot( uAngle * TAU ) * ( ( q - 0.5 ) * A ) * cells;
	vec2 fr = fract( g );
	vec2 gd = min( fr, 1.0 - fr );
	float d = min( gd.x, gd.y );
	float w = ( 0.8 + uColor * 3.0 ) * pxs() / ( uRes.y / cells );  // line half-width as a fraction of a cell
	float line = smoothstep( w + 0.02, w, d );

	float m = clamp( wl * uRes.y * 0.04, 0.0, 1.0 );
	vec3 lineCol = hsv2rgb( vec3( uHue + m * 0.4, 0.75 - 0.4 * m, 0.6 + 0.4 * m ) );
	if( uHue < 0.001 )
		lineCol = mix( vec3( 0.55 ), vec3( 1.0 ), m );

	vec4 img = C( mirrorUV( q ) );
	vec3 col = img.rgb * uDetail;
	col = mix( col, lineCol, line );
	return vec4( col, img.a );
}

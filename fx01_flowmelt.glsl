// FLOW MELT - the picture is smeared along the video's own motion and drips downhill off bright edges.
// Amount: how long the melt persists   Scale: ripple size   Detail: drip off edges
// Angle: gravity direction   Hue: colour drift per frame   Flow Gain: how hard motion pushes
vec4 effect( vec2 uv )
{
	vec4 cur = C( uv );
	vec2 px = 1.0 / uRes;
	vec2 f = FL( uv ) * ( 0.5 + uFlowGain * 8.0 );

	float a = uAngle * TAU - PI * 0.5;  // default Angle 0 -> gravity points down
	vec2 g = vec2( cos( a ), sin( a ) ) * vec2( 1.0 / asp(), 1.0 );

	float lx = luma( C( uv + vec2( px.x * 2.0, 0.0 ) ).rgb ) - luma( C( uv - vec2( px.x * 2.0, 0.0 ) ).rgb );
	float ly = luma( C( uv + vec2( 0.0, px.y * 2.0 ) ).rgb ) - luma( C( uv - vec2( 0.0, px.y * 2.0 ) ).rgb );

	float n = vnoise( uv * vec2( asp(), 1.0 ) * ( 2.0 + uScale * 14.0 ) + uT * 0.3 ) - 0.5;
	float n2 = vnoise( uv * vec2( asp(), 1.0 ) * ( 2.0 + uScale * 14.0 ) - uT * 0.25 + 9.1 ) - 0.5;

	vec2 disp = f
	          + g * ( 0.0015 + 0.006 * uAmt ) * ( 0.4 + luma( cur.rgb ) )
	          + vec2( lx, ly ) * 0.02 * uDetail
	          + vec2( n, n2 ) * 0.004 * uAmt;

	vec2 src = uv - disp;
	vec4 fb = 0.4 * FB( src ) + 0.15 * ( FB( src + vec2( px.x, 0.0 ) ) + FB( src - vec2( px.x, 0.0 ) ) +
	                                      FB( src + vec2( 0.0, px.y ) ) + FB( src - vec2( 0.0, px.y ) ) );
	fb.rgb = hueShift( fb.rgb, uHue * 0.01 );

	float persist = 0.86 + 0.135 * uAmt;
	// new picture leaks in where the video is moving so the melt keeps being fed
	float feed = clamp( length( f ) * 60.0, 0.0, 0.5 );
	persist = persist * ( 1.0 - feed * 0.5 );
	if( uSeed > 0.5 )
		persist = 0.0;
	return mix( cur, fb, persist );
}

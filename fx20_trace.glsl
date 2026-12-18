// TRACE - edges (or motion) leave glowing trails that fade slowly; the picture stays dim underneath.
// Amount: trail length   Scale: edge width   Detail: 0 = trace edges, 1 = trace motion
// Angle: trails drift in this direction (0 = still)   Hue: trail hue   Color: 0 = white trails, 1 = rainbow
// Speed: how fast the trail colour cycles
vec4 effect( vec2 uv )
{
	vec4 cur = C( uv );
	vec2 e = ( 1.0 + uScale * 3.0 ) * pxs() / uRes;
	float gx = luma( C( uv + vec2( e.x, 0.0 ) ).rgb ) - luma( C( uv - vec2( e.x, 0.0 ) ).rgb );
	float gy = luma( C( uv + vec2( 0.0, e.y ) ).rgb ) - luma( C( uv - vec2( 0.0, e.y ) ).rgb );
	float edge = clamp( length( vec2( gx, gy ) ) * 4.0, 0.0, 1.0 );
	float motion = clamp( length( cur.rgb - Pv( uv ).rgb ) * 4.0, 0.0, 1.0 );
	float src = mix( edge, motion, uDetail );

	float a = uAngle * TAU;
	vec2 drift = vec2( cos( a ), sin( a ) ) * 0.0015 * step( 0.001, uAngle );
	drift.x /= asp();
	vec3 trail = ST( uv - drift ).rgb * ( 0.8 + 0.19 * uAmt );

	vec3 fresh = mix( vec3( 1.0 ), hsv2rgb( vec3( uHue + uT * 0.1 + uv.x * 0.15, 0.85, 1.0 ) ), clamp( uColor * 2.0, 0.0, 1.0 ) );
	trail = max( trail, fresh * src );
	gState = vec4( trail, 1.0 );

	return vec4( cur.rgb * 0.3 + trail, cur.a );
}

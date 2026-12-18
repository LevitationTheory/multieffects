// GLITCH - sliced rows, displaced blocks, RGB split and channel corruption.
// Amount: how much is glitching   Scale: slice height   Detail: shift distance
// Angle: RGB split direction   Hue: colour corruption   Color: RGB split amount   Speed: glitch rate
vec4 effect( vec2 uv )
{
	float seed = floor( uT * 3.0 );

	// horizontal slices
	float rows = 6.0 + ( 1.0 - uScale ) * 90.0;
	float ry = floor( uv.y * rows );
	float rr = hash21( vec2( ry, seed ) );
	float sliceOn = step( 1.0 - uAmt * 0.6, rr );
	float shift = ( hash21( vec2( ry + 7.0, seed ) ) - 0.5 ) * ( 0.05 + uDetail * 0.5 );

	// blocks
	vec2 bgrid = vec2( 14.0, 8.0 );
	vec2 bid = floor( uv * bgrid );
	float br = hash21( bid + seed * 3.7 );
	float blockOn = step( 1.0 - uAmt * 0.25, br );
	vec2 bshift = ( hash22( bid + seed + 11.0 ) - 0.5 ) * ( 0.05 + uDetail * 0.4 );

	vec2 p = uv + vec2( shift * sliceOn, 0.0 ) + bshift * blockOn;
	p = mirrorUV( p );

	float a = uAngle * TAU;
	vec2 sp = vec2( cos( a ), sin( a ) ) * uColor * 0.03 * ( 0.3 + sliceOn + blockOn );
	sp.x /= asp();
	vec3 col = vec3( C( mirrorUV( p + sp ) ).r, C( p ).g, C( mirrorUV( p - sp ) ).b );

	// colour corruption in glitching regions
	float hit = max( sliceOn, blockOn );
	if( hit > 0.5 && hash21( vec2( ry, bid.x + seed ) ) < uHue )
	{
		col = col.gbr;
		col = mix( col, 1.0 - col, step( 0.8, hash21( bid + seed ) ) );
	}
	// scan noise
	col += ( hash21( uv * uRes + seed ) - 0.5 ) * 0.1 * uAmt * sliceOn;
	return vec4( col, C( uv ).a );
}

// PSY - liquid domain warp, kaleidoscope and cycling psychedelic palette.
// Amount: warp strength   Scale: warp frequency   Detail: ring interference
// Angle: kaleidoscope segments (0 = off)   Hue: palette phase   Color: palette recolour amount
vec4 effect( vec2 uv )
{
	vec2 A = vec2( asp(), 1.0 );
	vec2 p = ( uv - 0.5 ) * A;
	float t = uT;

	float segs = floor( uAngle * 12.0 );
	if( segs >= 2.0 )
	{
		float a = atan( p.y, p.x ) + t * 0.1;
		float seg = TAU / segs;
		a = abs( mod( a, seg ) - 0.5 * seg );
		p = length( p ) * vec2( cos( a ), sin( a ) );
	}

	float w = uAmt * 0.3;
	float fr = 3.0 + uScale * 9.0;
	for( int i = 0; i < 4; i++ )
	{
		float fi = float( i ) + 1.0;
		p += w / fi * vec2( sin( p.y * fr * fi + t * ( 0.7 + 0.2 * fi ) ), cos( p.x * fr * fi - t * 0.9 ) );
	}

	vec2 q = mirrorUV( p / A + 0.5 );
	vec4 c = C( q );
	float l = luma( c.rgb );

	vec3 pal = 0.5 + 0.5 * cos( TAU * ( l * 1.5 + vec3( 0.0, 0.33, 0.67 ) + uHue + t * 0.08 ) );
	vec3 col = mix( c.rgb, pal * ( 0.4 + 0.8 * l ), uColor );

	float rings = sin( length( p ) * ( 14.0 + uScale * 30.0 ) - t * 2.0 + l * 6.0 );
	col *= 1.0 + uDetail * 0.5 * rings;
	return vec4( col, c.a );
}

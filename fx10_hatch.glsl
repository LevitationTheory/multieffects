// HATCH - pen-and-ink cross-hatching; darker areas collect more layers of lines.
// Amount: ink density   Scale: line spacing   Detail: number of hatch layers
// Angle: hatch direction   Hue: ink tint   Color: 0 = black ink, 1 = ink takes the picture's colour
// Speed: hand wobble
float hatchLine( vec2 p, float ang, float freq, float width )
{
	vec2 q = rot( ang ) * p;
	float v = abs( fract( q.y * freq ) - 0.5 ) * 2.0;  // 0 at the line centre, 1 between lines
	return smoothstep( width + 0.12, width - 0.02, v );
}

vec4 effect( vec2 uv )
{
	vec2 A = vec2( asp(), 1.0 );
	vec4 base = C( uv );
	vec2 px = 1.5 / uRes;
	float l = 0.4 * luma( base.rgb ) + 0.15 * ( luma( C( uv + vec2( px.x, 0.0 ) ).rgb ) + luma( C( uv - vec2( px.x, 0.0 ) ).rgb ) +
	                                             luma( C( uv + vec2( 0.0, px.y ) ).rgb ) + luma( C( uv - vec2( 0.0, px.y ) ).rgb ) );
	float dark = clamp( ( 1.0 - l ) * ( 0.6 + uAmt * 2.2 ), 0.0, 1.0 );

	vec2 p = uv * A;
	p += ( vec2( vnoise( p * 25.0 + uT ), vnoise( p * 25.0 - uT + 9.0 ) ) - 0.5 ) * 0.004 * step( 0.001, uT );

	float freq = 40.0 + ( 1.0 - uScale ) * 160.0;
	float base_a = uAngle * TAU;
	int layers = 1 + int( uDetail * 3.0 + 0.5 );
	float ink = 0.0;
	for( int i = 0; i < 4; i++ )
	{
		if( i >= layers )
			break;
		float fi = float( i );
		float lo = fi / float( layers );
		float cover = clamp( ( dark - lo ) * float( layers ), 0.0, 1.0 );
		float a = base_a + fi * PI * 0.25 * ( mod( fi, 2.0 ) < 0.5 ? 1.0 : 3.0 );
		ink = max( ink, hatchLine( p, a, freq, cover * 0.8 ) * step( 0.01, cover ) );
	}
	vec3 paper = vec3( 0.96, 0.94, 0.88 );
	vec3 inkCol = mix( vec3( 0.06, 0.06, 0.09 ), base.rgb * 0.55, uColor );
	inkCol = mix( inkCol, hsv2rgb( vec3( uHue, 0.75, 0.35 ) ), step( 0.001, uHue ) * ( 1.0 - uColor ) );
	return vec4( mix( paper, inkCol, ink ), base.a );
}

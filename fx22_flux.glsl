// FLUX - the picture flows like ink in a curl-noise current, with video motion stirring it too.
// Amount: current strength   Scale: eddy size   Detail: second, finer layer of eddies
// Angle: drift direction (0 = none)   Hue: colour drift   Color: how fast the live picture refills
// Speed: current evolution   Flow Gain: how much video motion stirs the ink
vec2 curl( vec2 p )
{
	float e = 0.02;
	float a = fbm( p + vec2( 0.0, e ) ) - fbm( p - vec2( 0.0, e ) );
	float b = fbm( p + vec2( e, 0.0 ) ) - fbm( p - vec2( e, 0.0 ) );
	return vec2( a, -b ) / ( 2.0 * e );
}

vec4 effect( vec2 uv )
{
	vec4 cur = C( uv );
	vec2 A = vec2( asp(), 1.0 );
	float sc = 1.5 + uScale * 6.0;
	vec2 p = uv * A * sc + vec2( uT * 0.2, -uT * 0.15 );
	vec2 v = curl( p ) + curl( p * 2.3 + 7.0 ) * uDetail * 0.6;
	v *= 0.0004 + 0.0035 * uAmt;
	float a = uAngle * TAU;
	v += vec2( cos( a ), sin( a ) ) * 0.0012 * step( 0.001, uAngle );
	v += FL( uv ) * uFlowGain * 6.0;
	v.x /= asp();

	vec4 fb = FB( uv - v );
	fb.rgb = hueShift( fb.rgb, uHue * 0.01 );
	float inject = 0.02 + uColor * 0.4;
	vec3 col = mix( fb.rgb, cur.rgb, inject );
	col *= 1.0 + length( v ) * 25.0;   // currents glow slightly
	return vec4( col, cur.a );
}

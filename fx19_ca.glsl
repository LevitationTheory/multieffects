// CA - chromatic aberration. The spectrum is smeared apart radially (lens) or along a direction.
// Amount: strength   Scale: 0 = radial lens fringe, 1 = straight along Angle   Detail: keep the centre sharp
// Angle: direction   Hue: spectrum rotation   Color: saturation of the fringes   Speed: pulsing
vec4 effect( vec2 uv )
{
	vec2 A = vec2( asp(), 1.0 );
	vec2 d = uv - 0.5;
	float r = length( d * A );
	float a = uAngle * TAU;
	vec2 lin = vec2( cos( a ), sin( a ) ) / vec2( asp(), 1.0 );
	vec2 dir = mix( d * 2.0, lin * 2.0, uScale );
	float falloff = mix( 1.0, smoothstep( 0.0, 0.7, r ), uDetail );
	float strength = uAmt * 0.06 * falloff * ( 1.0 + 0.4 * sin( uT ) * step( 0.001, uT ) );

	vec3 acc = vec3( 0.0 );
	vec3 wsum = vec3( 0.0 );
	const int N = 11;
	for( int i = 0; i < N; i++ )
	{
		float t = float( i ) / float( N - 1 );
		vec3 w = clamp( vec3( 1.5 - abs( 4.0 * t - 3.0 ), 1.5 - abs( 4.0 * t - 2.0 ), 1.5 - abs( 4.0 * t - 1.0 ) ), 0.0, 1.0 );
		w = abs( hueShift( w, uHue ) );   // rotate which wavelengths go where
		acc += C( mirrorUV( uv + dir * ( t - 0.5 ) * strength ) ).rgb * w;
		wsum += w;
	}
	vec3 col = acc / max( wsum, vec3( 1e-3 ) );
	float g = luma( col );
	col = mix( vec3( g ), col, 0.5 + uColor );
	return vec4( col, C( uv ).a );
}

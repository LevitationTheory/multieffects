// MODULO - the picture wraps: coordinates tile and colour values wrap around like an integer overflow.
// Amount: colour wrap amount   Scale: tile count   Detail: 0 = plain repeat, 1 = mirrored repeat
// Angle: tile rotation   Hue: colour offset (animates with Speed)   Color: per-channel wrap spread
vec4 effect( vec2 uv )
{
	float n = 1.0 + uScale * 9.0;
	vec2 A = vec2( asp(), 1.0 );
	vec2 p = rot( uAngle * TAU ) * ( ( uv - 0.5 ) * A );
	vec2 q = p * n + 0.5;
	vec2 rep = fract( q );
	vec2 mir = 1.0 - abs( mod( q, 2.0 ) - 1.0 );
	vec2 t = mix( rep, mir, uDetail );
	vec4 c = C( t );

	float k = 1.0 + uAmt * uAmt * 7.0;
	vec3 kk = k * ( 1.0 + vec3( 0.0, uColor * 0.5, uColor ) );
	vec3 w = fract( c.rgb * kk + uHue + uT * 0.1 );
	vec3 col = mix( c.rgb, w, clamp( uAmt * 5.0, 0.0, 1.0 ) );
	return vec4( col, c.a );
}

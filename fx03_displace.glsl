// DISPLACE - the picture is used as its own displacement map, optionally stirred with noise.
// Amount: strength   Scale: noise size   Detail: 0 = brightness pushes along Angle, 1 = colour steers freely
// Angle: push direction   Hue: noise warp amount   Color: RGB split along the displacement
vec4 effect( vec2 uv )
{
	vec4 c0 = C( uv );
	float a = uAngle * TAU;
	vec2 dir = vec2( cos( a ), sin( a ) );
	float l = luma( c0.rgb );
	vec2 byLuma = dir * ( l - 0.5 ) * 2.0;
	vec2 byColor = vec2( c0.r - c0.b, c0.g - 0.5 * ( c0.r + c0.b ) ) * 2.0;
	vec2 off = mix( byLuma, byColor, uDetail ) * uAmt * 0.25;

	float s = 2.0 + uScale * 14.0;
	vec2 p = uv * vec2( asp(), 1.0 ) * s;
	vec2 nw = vec2( fbm( p + uT * 0.3 ), fbm( p + 31.7 - uT * 0.3 ) ) - 0.5;
	off += nw * uHue * uAmt * 0.5;
	off.x /= asp();

	float k = uColor * 0.8;
	vec3 col = vec3( C( mirrorUV( uv + off * ( 1.0 + k ) ) ).r,
	                 C( mirrorUV( uv + off ) ).g,
	                 C( mirrorUV( uv + off * ( 1.0 - k ) ) ).b );
	return vec4( col, c0.a );
}

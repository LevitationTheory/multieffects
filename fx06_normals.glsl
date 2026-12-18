// NORMALS - brightness is read as a height map and turned into a normal map, then relit.
// Amount: bump strength   Scale: light height   Detail: 0 = raw normal map, 1 = lit picture
// Angle: light direction (animates with Speed)   Hue: light tint   Color: specular
float hgt( vec2 p ) { return depthOf( p ); }

vec4 effect( vec2 uv )
{
	vec2 e = 1.5 * pxs() / uRes;
	float gx = hgt( uv + vec2( e.x, 0.0 ) ) - hgt( uv - vec2( e.x, 0.0 ) );
	float gy = hgt( uv + vec2( 0.0, e.y ) ) - hgt( uv - vec2( 0.0, e.y ) );
	float str = 2.0 + uAmt * 40.0;
	vec3 n = normalize( vec3( -gx * str, -gy * str, 1.0 ) );

	vec4 base = C( uv );
	vec3 normalMap = n * 0.5 + 0.5;

	float az = uAngle * TAU + uT;
	float el = 0.25 + uScale * 1.2;
	vec3 Ld = normalize( vec3( cos( az ) * cos( el ), sin( az ) * cos( el ), sin( el ) ) );
	vec3 lightCol = mix( vec3( 1.0 ), hsv2rgb( vec3( uHue, 0.5, 1.0 ) ), step( 0.001, uHue ) );
	float diff = max( dot( n, Ld ), 0.0 );
	vec3 H = normalize( Ld + vec3( 0.0, 0.0, 1.0 ) );
	float spec = pow( max( dot( n, H ), 0.0 ), 32.0 ) * uColor * 1.5;
	vec3 lit = base.rgb * ( 0.2 + 0.9 * diff ) * lightCol + spec * lightCol;

	return vec4( mix( normalMap, lit, uDetail ), base.a );
}

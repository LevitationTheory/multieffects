// DEPTH - brightness becomes a height field and a virtual camera orbits it (parallax occlusion mapping).
// Amount: camera travel   Scale: which height stays pinned   Detail: depth-of-field blur
// Angle: orbit phase   Hue / Color: depth fog tint
vec4 effect( vec2 uv )
{
	float ang = uAngle * TAU;
	vec2 cam = vec2( cos( uT + ang ), sin( uT * 0.83 + ang ) ) * ( 0.01 + 0.13 * uAmt );
	cam.x /= asp();

	const int N = 20;
	float layer = 1.0 / float( N );
	vec2 dUV = cam * layer;
	vec2 q = uv + cam * uScale;
	float curL = 0.0;
	float dm = 1.0 - depthOf( q );
	for( int i = 0; i < N; i++ )
	{
		if( curL >= dm )
			break;
		q -= dUV;
		dm = 1.0 - depthOf( q );
		curL += layer;
	}
	q = mirrorUV( q );

	// depth of field: blur grows away from the pinned height
	float coc = uDetail * abs( curL - ( 1.0 - uScale ) ) * 0.03;
	vec4 col = C( q );
	if( coc > 0.0005 )
	{
		vec4 acc = col;
		for( int i = 0; i < 8; i++ )
		{
			float a = float( i ) * 0.785398;
			acc += C( q + vec2( cos( a ), sin( a ) * asp() ) * coc * vec2( 1.0 / asp(), 1.0 ) );
		}
		col = acc / 9.0;
	}
	vec3 fog = hsv2rgb( vec3( uHue + curL * 0.6, 0.7, 0.9 ) );
	col.rgb = mix( col.rgb, col.rgb * fog * 1.7, uColor * uColor * 0.8 );
	return col;
}

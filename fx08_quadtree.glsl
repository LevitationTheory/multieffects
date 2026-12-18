// QUADTREE - busy areas are split into small squares, flat areas stay as big ones.
// Amount: sensitivity (more splits)   Scale: outline width   Detail: maximum depth
// Hue / Color: outline colour   Speed: cells pulse
vec4 effect( vec2 uv )
{
	float thr0 = mix( 0.06, 0.0008, sqrt( uAmt ) );
	int maxL = 2 + int( uDetail * 6.0 + 0.5 );
	vec3 mean = vec3( 0.0 );
	float lvlF = 0.0;
	float n = 1.0;
	for( int L = 0; L < 9; L++ )
	{
		n = exp2( float( L ) );
		vec2 id = floor( uv * n );
		vec2 c0 = id / n;
		float sz = 1.0 / n;
		vec3 m = vec3( 0.0 );
		float m2 = 0.0;
		for( int j = 0; j < 3; j++ )
		{
			for( int i = 0; i < 3; i++ )
			{
				vec3 s = C( c0 + ( vec2( float( i ), float( j ) ) + 0.5 ) / 3.0 * sz ).rgb;
				m += s;
				m2 += dot( s, s );
			}
		}
		m /= 9.0;
		mean = m;
		float var = m2 / 9.0 - dot( m, m );
		float pulse = 1.0 + 0.6 * sin( uT * 2.0 + hash21( id + float( L ) ) * TAU ) * step( 0.001, uT );
		lvlF = float( L );
		if( var < thr0 * pulse || L >= maxL )
			break;
	}
	vec2 f = fract( uv * n );
	vec2 dpx = min( f, 1.0 - f ) / n * uRes;  // distance to the cell border in pixels
	float dist = min( dpx.x, dpx.y );
	float w = ( 0.4 + uScale * 3.0 ) * pxs();
	float line = 1.0 - smoothstep( w - 0.5, w + 0.5, dist );
	vec3 lineCol = mix( vec3( 0.0 ), hsv2rgb( vec3( uHue + lvlF * 0.05, 0.8, 1.0 ) ), clamp( uColor * 2.0, 0.0, 1.0 ) );
	if( uColor < 0.5 && uHue < 0.001 )
		lineCol = vec3( 0.0 );
	return vec4( mix( mean, lineCol, line * step( 0.02, uScale ) ), C( uv ).a );
}

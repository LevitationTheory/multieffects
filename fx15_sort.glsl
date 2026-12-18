// SORT - pixel sorting. Runs of pixels whose brightness is inside a window are re-ordered by brightness.
// Amount: brightness threshold (low edge of the window)   Scale: run length   Detail: width of the window
// Angle: sort direction   Color: below 0.5 sorts dark->light, above sorts light->dark   Speed: threshold wobble
const int NS = 24;   // how far we scan for the ends of a run (each way)
const int K = 16;    // samples that are ranked inside a run

vec4 effect( vec2 uv )
{
	float a = uAngle * TAU;
	vec2 dir = vec2( cos( a ), sin( a ) ) / uRes;     // one pixel
	float stride = ( 1.0 + uScale * 7.0 ) * pxs();
	float lo = clamp( uAmt * 0.9 + 0.06 * sin( uT ), 0.0, 0.95 );
	float hi = min( 1.0, lo + 0.08 + uDetail * 0.92 );

	vec4 c0 = C( uv );
	float l0 = luma( c0.rgb );
	if( l0 < lo || l0 > hi )
		return c0;

	int back = 0, fwd = 0;
	for( int i = 1; i <= NS; i++ )
	{
		float l = luma( C( uv - dir * stride * float( i ) ).rgb );
		if( l < lo || l > hi )
			break;
		back = i;
	}
	for( int i = 1; i <= NS; i++ )
	{
		float l = luma( C( uv + dir * stride * float( i ) ).rgb );
		if( l < lo || l > hi )
			break;
		fwd = i;
	}
	float runLen = float( back + fwd );
	if( runLen < 1.0 )
		return c0;

	vec2 start = uv - dir * stride * float( back );
	float lum[K];
	vec3 col[K];
	for( int j = 0; j < K; j++ )
	{
		float fj = float( j ) / float( K - 1 );
		vec3 s = C( start + dir * stride * runLen * fj ).rgb;
		lum[ j ] = luma( s );
		col[ j ] = s;
	}

	float p = float( back ) / runLen;
	if( uColor > 0.5 )
		p = 1.0 - p;
	int target = int( p * float( K - 1 ) + 0.5 );

	vec3 res = col[ 0 ];
	for( int j = 0; j < K; j++ )
	{
		int r = 0;
		for( int i = 0; i < K; i++ )
		{
			if( lum[ i ] < lum[ j ] || ( lum[ i ] == lum[ j ] && i < j ) )
				r++;
		}
		if( r == target )
			res = col[ j ];
	}
	return vec4( res, c0.a );
}

// LINES - the picture redrawn as scan lines that swell and wobble with brightness (Unknown Pleasures style).
// Amount: wobble height   Scale: line density   Detail: 0 = even lines, 1 = thickness follows brightness
// Angle: line direction   Hue: line tint   Color: 0 = mono lines, 1 = picture colours   Speed: ripple
vec4 effect( vec2 uv )
{
	vec2 A = vec2( asp(), 1.0 );
	mat2 R = rot( uAngle * TAU );
	mat2 Ri = transpose( R );
	vec2 p = R * ( ( uv - 0.5 ) * A );
	float n = 20.0 + uScale * 100.0;     // lines per picture height
	float idc = floor( p.y * n );

	float cov = 0.0;
	vec3 lc = vec3( 0.0 );
	float aa = 0.8 / uRes.y;
	for( int j = -2; j <= 2; j++ )
	{
		float id = idc + float( j );
		float yc = ( id + 0.5 ) / n;
		vec2 sp = ( Ri * vec2( p.x, yc ) ) / A + 0.5;
		vec4 s = C( mirrorUV( sp ) );
		float l = luma( s.rgb );
		float ypos = yc + ( l - 0.5 ) * uAmt * 6.0 / n;
		ypos += sin( p.x * 12.0 + uT * 2.0 + id ) * 0.12 / n * step( 0.001, uT );
		float th = ( 0.05 + 0.45 * mix( 0.5, l, uDetail ) ) / n;
		float d = abs( p.y - ypos );
		float c = smoothstep( th + aa, th - aa, d );
		if( c > cov )
		{
			cov = c;
			lc = s.rgb;
		}
	}
	vec3 tint = uHue > 0.001 ? hsv2rgb( vec3( uHue, 0.7, 1.0 ) ) : vec3( 1.0 );
	vec3 lineCol = mix( tint, lc * 1.4 + 0.1, clamp( uColor * 2.0, 0.0, 1.0 ) );
	return vec4( lineCol * cov, C( uv ).a );
}

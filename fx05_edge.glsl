// EDGE - Sobel edge detection. Amount: gain   Scale: line width   Detail: threshold
// Angle: how much of the picture stays under the lines   Hue: edge colour offset
// Color: 0 = white edges, 1 = edges coloured by their direction
vec4 effect( vec2 uv )
{
	vec2 e = ( 1.0 + uScale * 4.0 ) * pxs() / uRes;
	float tl = luma( C( uv + vec2( -e.x, e.y ) ).rgb );
	float t  = luma( C( uv + vec2( 0.0, e.y ) ).rgb );
	float tr = luma( C( uv + vec2( e.x, e.y ) ).rgb );
	float l  = luma( C( uv + vec2( -e.x, 0.0 ) ).rgb );
	float r  = luma( C( uv + vec2( e.x, 0.0 ) ).rgb );
	float bl = luma( C( uv + vec2( -e.x, -e.y ) ).rgb );
	float b  = luma( C( uv + vec2( 0.0, -e.y ) ).rgb );
	float br = luma( C( uv + vec2( e.x, -e.y ) ).rgb );
	float gx = ( tr + 2.0 * r + br ) - ( tl + 2.0 * l + bl );
	float gy = ( tl + 2.0 * t + tr ) - ( bl + 2.0 * b + br );
	float m = length( vec2( gx, gy ) ) * ( 0.5 + uAmt * 6.0 );
	float thr = uDetail * 0.6;
	float edge = smoothstep( thr, thr + 0.12, m );

	vec4 base = C( uv );
	vec3 ec = mix( vec3( 1.0 ), hsv2rgb( vec3( atan( gy, gx ) / TAU + 0.5 + uHue, 0.85, 1.0 ) ), uColor );
	if( uColor < 0.001 )
		ec = hsv2rgb( vec3( uHue, uHue > 0.001 ? 0.8 : 0.0, 1.0 ) );
	vec3 col = base.rgb * uAngle * 0.9;
	col = mix( col, ec, edge );
	return vec4( col, base.a );
}

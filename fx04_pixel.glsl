// PIXEL - mosaic. Amount: block size   Scale: block aspect (0.5 = square)   Detail: posterize
// Angle: grid rotation   Hue: per-block hue scatter   Color: gaps between blocks   Speed: block shimmer
vec4 effect( vec2 uv )
{
	float cell = ( 1.0 + uAmt * uAmt * 110.0 ) * pxs();    // px
	float ratio = exp( ( uScale - 0.5 ) * 2.0 );
	vec2 cs = vec2( cell * ratio, cell / ratio ) / uRes.y; // block size in height units

	vec2 A = vec2( asp(), 1.0 );
	mat2 R = rot( uAngle * TAU );
	vec2 p = R * ( ( uv - 0.5 ) * A );
	vec2 g = floor( p / cs );
	vec2 f = fract( p / cs );
	vec2 cp = ( g + 0.5 ) * cs;
	vec2 suv = ( transpose( R ) * cp ) / A + 0.5;           // transpose of a rotation = its inverse

	// shimmer: blocks occasionally borrow a neighbour's colour
	float tick = floor( uT * 3.0 );
	vec2 j = ( hash22( g + tick ) - 0.5 ) * 2.0;
	suv += step( 0.92, hash21( g * 1.7 + tick ) ) * j * cs / A * 1.5;

	vec4 col = C( mirrorUV( suv ) );
	col.rgb = hueShift( col.rgb, ( hash21( g + 3.3 ) - 0.5 ) * uHue );
	if( uDetail > 0.02 )
	{
		float lv = mix( 32.0, 2.0, uDetail );
		col.rgb = floor( col.rgb * lv + 0.5 ) / lv;
	}
	float gap = uColor * 0.4;
	vec2 e = min( f, 1.0 - f );
	float inside = step( gap * 0.5, e.x ) * step( gap * 0.5, e.y );
	col.rgb *= mix( 0.0, 1.0, inside );
	return col;
}

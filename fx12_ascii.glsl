// ASCII - the picture is rebuilt from text characters chosen by brightness.
// Amount: contrast   Scale: character size   Detail: how much of the picture shows behind the text
// Angle: scroll the glyph grid downward   Hue: text tint   Color: 0 = tinted mono, 1 = picture colours
// Speed: glyph flicker
const uint GLYPHS[10] = uint[10]( 0u, 131072u, 131200u, 14336u, 459200u, 4357252u, 27070835u, 11512810u, 22511061u, 15728622u );

float glyphPixel( int idx, vec2 f )
{
	int px = int( clamp( floor( f.x * 5.0 ), 0.0, 4.0 ) );
	int py = int( clamp( floor( ( 1.0 - f.y ) * 5.0 ), 0.0, 4.0 ) );
	uint bits = GLYPHS[ idx ];
	return float( ( bits >> uint( px + 5 * py ) ) & 1u );
}

vec4 effect( vec2 uv )
{
	float cs = ( 7.0 + uScale * 30.0 ) * pxs();   // cell height in pixels
	vec2 cell = vec2( cs * 0.8, cs );
	vec2 pix = uv * uRes;
	pix.y += uAngle * uRes.y * 2.0 + 0.0;       // scroll the grid
	vec2 g = floor( pix / cell );
	vec2 f = fract( pix / cell );
	vec2 cuv = vec2( ( g.x + 0.5 ) * cell.x / uRes.x, ( ( g.y + 0.5 ) * cell.y - uAngle * uRes.y * 2.0 ) / uRes.y );
	cuv = mirrorUV( cuv );

	// mean colour of the cell
	vec3 m = vec3( 0.0 );
	for( int j = 0; j < 3; j++ )
		for( int i = 0; i < 3; i++ )
			m += C( mirrorUV( cuv + ( vec2( float( i ), float( j ) ) - 1.0 ) * cell / uRes * 0.33 ) ).rgb;
	m /= 9.0;
	float l = luma( m );
	l = clamp( ( l - 0.5 ) * ( 1.0 + uAmt * 2.5 ) + 0.5, 0.0, 1.0 );
	float flick = ( hash21( g + floor( uT * 4.0 ) ) - 0.5 ) * 0.25 * step( 0.001, uT );
	int idx = int( clamp( floor( ( l + flick ) * 9.999 ), 0.0, 9.0 ) );

	float on = glyphPixel( idx, f );
	vec3 tint = mix( hsv2rgb( vec3( uHue + 0.33, 0.9, 1.0 ) ), m / max( luma( m ), 0.05 ), uColor );
	if( uHue < 0.001 )
		tint = mix( vec3( 0.35, 1.0, 0.45 ), m / max( luma( m ), 0.05 ), uColor );
	vec3 fg = clamp( tint * ( 0.5 + l ), 0.0, 1.0 );
	vec3 bg = C( uv ).rgb * uDetail * 0.6;
	return vec4( mix( bg, fg, on ), C( uv ).a );
}

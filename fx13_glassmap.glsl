// GLASS MAP - the picture seen through textured glass: fluted ribs blending into bubbled cells.
// Amount: refraction   Scale: glass pattern size   Detail: 0 = fluted ribs, 1 = domed cells
// Angle: ribs rotation / light direction   Hue: glass tint (0 = clear)   Color: dispersion   Speed: drift
float voro( vec2 p, out vec2 cid )
{
	vec2 i = floor( p ), f = fract( p );
	float md = 8.0;
	cid = i;
	for( int y = -1; y <= 1; y++ )
	{
		for( int x = -1; x <= 1; x++ )
		{
			vec2 g = vec2( float( x ), float( y ) );
			vec2 o = hash22( i + g );
			o = 0.5 + 0.5 * sin( uT * 0.5 + TAU * o );
			vec2 r = g + o - f;
			float d = dot( r, r );
			if( d < md )
			{
				md = d;
				cid = i + g;
			}
		}
	}
	return sqrt( md );
}

float glassN() { return 4.0 + uScale * 26.0; }  // glass cells per picture height

// Height of the glass in "cell" units, so its gradient is independent of the pattern size.
float glassH( vec2 p )  // p in aspect-corrected, rotated space
{
	float n = glassN();
	float x = fract( p.x * n + uT * 0.05 ) - 0.5;
	float rib = cos( x * PI );                           // smooth cylindrical flute
	vec2 cid;
	float d = voro( p * n * 0.6, cid );
	float dome = clamp( 1.0 - d * d * 1.3, 0.0, 1.0 );  // smooth bubble
	return mix( rib, dome, uDetail );
}

vec4 effect( vec2 uv )
{
	vec2 A = vec2( asp(), 1.0 );
	mat2 R = rot( uAngle * TAU );
	vec2 p = R * ( uv * A );
	float n = glassN();
	float e = 0.12 / n;                                  // a fraction of one glass cell
	float h = glassH( p );
	// gradient per glass cell (so the strength of the refraction does not depend on Scale)
	vec2 g = vec2( glassH( p + vec2( e, 0.0 ) ) - glassH( p - vec2( e, 0.0 ) ),
	               glassH( p + vec2( 0.0, e ) ) - glassH( p - vec2( 0.0, e ) ) ) / ( 2.0 * e * n );
	vec2 off = transpose( R ) * g;     // back to screen space
	off = off / A * uAmt * 0.05;

	float k = uColor * 0.7;
	vec3 col = vec3( C( mirrorUV( uv + off * ( 1.0 + k ) ) ).r,
	                 C( mirrorUV( uv + off ) ).g,
	                 C( mirrorUV( uv + off * ( 1.0 - k ) ) ).b );

	vec3 nrm = normalize( vec3( -g * 0.7, 1.0 ) );
	float la = uAngle * TAU + 0.8;
	vec3 Ld = normalize( vec3( cos( la ) * 0.5, sin( la ) * 0.5, 0.8 ) );
	float spec = pow( max( dot( nrm, normalize( Ld + vec3( 0.0, 0.0, 1.0 ) ) ), 0.0 ), 40.0 );
	vec3 tint = mix( vec3( 1.0 ), hsv2rgb( vec3( uHue, 0.5, 1.0 ) ), step( 0.001, uHue ) * 0.6 );
	col = col * tint * ( 0.85 + 0.15 * h ) + spec * 0.35;
	return vec4( col, C( uv ).a );
}

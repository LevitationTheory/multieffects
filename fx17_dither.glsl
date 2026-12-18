// DITHER - ordered (Bayer) or noise dithering with few colour levels.
// Amount: fewer colour levels   Scale: dot size   Detail: 0 = Bayer pattern, 1 = noise
// Hue: duotone colour   Color: 0 = per-channel levels, 1 = duotone   Speed: pattern crawl
const float BAYER[64] = float[64](
	0.000000, 0.500000, 0.125000, 0.625000, 0.031250, 0.531250, 0.156250, 0.656250,
	0.750000, 0.250000, 0.875000, 0.375000, 0.781250, 0.281250, 0.906250, 0.406250,
	0.187500, 0.687500, 0.062500, 0.562500, 0.218750, 0.718750, 0.093750, 0.593750,
	0.937500, 0.437500, 0.812500, 0.312500, 0.968750, 0.468750, 0.843750, 0.343750,
	0.046875, 0.546875, 0.171875, 0.671875, 0.015625, 0.515625, 0.140625, 0.640625,
	0.796875, 0.296875, 0.921875, 0.421875, 0.765625, 0.265625, 0.890625, 0.390625,
	0.234375, 0.734375, 0.109375, 0.609375, 0.203125, 0.703125, 0.078125, 0.578125,
	0.984375, 0.484375, 0.859375, 0.359375, 0.953125, 0.453125, 0.828125, 0.328125 );

vec4 effect( vec2 uv )
{
	float ps = ( 1.0 + floor( uScale * 7.0 ) ) * max( floor( pxs() + 0.5 ), 1.0 );
	vec2 cell = floor( uv * uRes / ps );
	vec2 suv = ( cell + 0.5 ) * ps / uRes;
	vec4 c0 = C( suv );

	vec2 bp = cell + floor( uT * 8.0 );
	int bx = int( mod( bp.x, 8.0 ) );
	int by = int( mod( bp.y, 8.0 ) );
	float t = mix( BAYER[ by * 8 + bx ], hash21( cell + floor( uT * 8.0 ) ), uDetail ) - 0.5;

	float lv = mix( 10.0, 2.0, uAmt );

	vec3 rgbQ = floor( c0.rgb * ( lv - 1.0 ) + t + 0.5 ) / ( lv - 1.0 );

	float l = luma( c0.rgb );
	float q = clamp( floor( l * ( lv - 1.0 ) + t + 0.5 ) / ( lv - 1.0 ), 0.0, 1.0 );
	vec3 dark = hsv2rgb( vec3( uHue, 0.8, 0.12 ) );
	vec3 light = hsv2rgb( vec3( uHue + 0.08, 0.25, 1.0 ) );
	vec3 duo = mix( dark, light, q );

	return vec4( mix( rgbQ, duo, uColor ), c0.a );
}

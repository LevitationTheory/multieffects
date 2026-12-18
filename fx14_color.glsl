// COLOR - a small grading stack. Neutral at Amount 0, Scale 0.5, Color 0.5, Hue 0, Detail 0, Angle 0 and Speed 0.
// Amount: contrast   Scale: gamma   Detail: posterize   Angle: split-tone hue (0 = off)
// Hue: hue rotation   Color: saturation   Speed: hue cycling
vec4 effect( vec2 uv )
{
	vec4 c0 = C( uv );
	vec3 c = c0.rgb;

	c = ( c - 0.5 ) * ( 1.0 + uAmt * 3.0 ) + 0.5;
	c = clamp( c, 0.0, 1.0 );
	c = pow( c, vec3( exp( ( uScale - 0.5 ) * -2.0 ) ) );
	c = hueShift( c, uHue + uT * 0.05 );
	float g = luma( c );
	c = mix( vec3( g ), c, uColor * 2.0 );

	if( uAngle > 0.001 )
	{
		vec3 tone = hsv2rgb( vec3( uAngle, 0.8, 1.0 ) );
		vec3 tone2 = hsv2rgb( vec3( uAngle + 0.5, 0.8, 1.0 ) );
		c += tone * ( 1.0 - g ) * 0.25 + tone2 * g * 0.15;
	}
	if( uDetail > 0.02 )
	{
		float lv = mix( 32.0, 2.0, uDetail );
		c = floor( c * lv + 0.5 ) / lv;
	}
	return vec4( c, c0.a );
}

// ECHO - classic video feedback. Each frame the previous result is zoomed, rotated and faded under the new picture.
// Amount: echo length   Scale: zoom (0.5 = none)   Detail: 0 = lighten trails, 1 = cross-fade
// Angle: rotation per frame (0.5 = none)   Hue: colour shift per echo   Color: RGB split of the echo
vec4 effect( vec2 uv )
{
	vec4 cur = C( uv );
	float rotA = ( uAngle - 0.5 ) * 0.12;
	float zoom = 1.0 + ( uScale - 0.5 ) * 0.1;
	vec2 A = vec2( asp(), 1.0 );
	vec2 p = ( uv - 0.5 ) * A;
	p = rot( rotA ) * p;
	p /= zoom;
	p = p / A + 0.5;

	vec2 o = vec2( uColor * 0.006, 0.0 );
	vec3 fb = vec3( FB( p + o ).r, FB( p ).g, FB( p - o ).b );
	fb = hueShift( fb, uHue * 0.03 );

	float decay = 0.5 + 0.49 * uAmt;
	vec3 lighten = max( cur.rgb, fb * decay );
	vec3 over = mix( cur.rgb, fb, decay );
	vec3 col = mix( lighten, over, uDetail );
	if( uSeed > 0.5 )
		col = cur.rgb;
	return vec4( col, cur.a );
}

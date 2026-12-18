// OPTICAL FLOW - shows the motion the plugin sees: colour = direction, brightness = speed, plus a vector grid.
// Amount: gain   Scale: vector grid density   Detail: how much picture shows underneath
// Hue: colour rotation   Color: colour vs white vectors   Flow Gain: extra sensitivity
float sdSeg( vec2 p, vec2 a, vec2 b )
{
	vec2 pa = p - a, ba = b - a;
	float h = clamp( dot( pa, ba ) / max( dot( ba, ba ), 1e-9 ), 0.0, 1.0 );
	return length( pa - ba * h );
}

vec4 effect( vec2 uv )
{
	vec4 base = C( uv );
	float gain = 20.0 + uAmt * 400.0 + uFlowGain * 400.0;
	vec2 fv = FL( uv );
	vec2 fpx = fv * uRes;  // pixels per frame
	float m = clamp( length( fpx ) * gain * 0.01, 0.0, 1.0 );
	float hue = atan( fpx.y, fpx.x ) / TAU + 0.5 + uHue;
	vec3 flowCol = mix( vec3( m ), hsv2rgb( vec3( hue, 1.0, m ) ), clamp( uColor * 2.0, 0.0, 1.0 ) );

	// vector field drawn as little needles
	float cellsY = 8.0 + uScale * 40.0;
	vec2 cells = vec2( cellsY * asp(), cellsY );
	vec2 id = floor( uv * cells ) + 0.5;
	vec2 cen = id / cells;
	vec2 fc = FL( cen );
	vec2 A = vec2( asp(), 1.0 );
	vec2 q = uv * A;
	vec2 c0 = cen * A;
	vec2 vec = fc * A * gain * 0.5;
	float len = length( vec );
	float maxLen = 0.9 / cellsY;
	if( len > maxLen )
		vec *= maxLen / len;
	float d = sdSeg( q, c0 - vec * 0.5, c0 + vec * 0.5 );
	float w = 0.35 / ( cellsY * 40.0 ) + 0.0005;
	float needle = smoothstep( w * 2.0, w * 0.5, d ) * step( 0.002, len );
	vec3 nCol = mix( vec3( 1.0 ), hsv2rgb( vec3( atan( fc.y, fc.x ) / TAU + 0.5 + uHue, 0.5, 1.0 ) ), clamp( uColor * 2.0, 0.0, 1.0 ) );

	vec3 col = base.rgb * uDetail * 0.8 + flowCol * 0.9;
	col = mix( col, nCol, needle );
	return vec4( col, base.a );
}

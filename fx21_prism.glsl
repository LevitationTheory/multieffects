// PRISM - a faceted crystal lens. The picture is cut into wedges that each refract in their own direction.
// Amount: refraction   Scale: size of the clear centre   Detail: number of facets (3-12)
// Angle: rotation   Hue: facet tint offset   Color: dispersion and tint   Speed: slow spin
vec4 effect( vec2 uv )
{
	vec2 A = vec2( asp(), 1.0 );
	vec2 p = ( uv - 0.5 ) * A;
	float n = 3.0 + floor( uDetail * 9.0 + 0.5 );
	float spin = uAngle * TAU + uT * 0.1;
	float r = length( p );
	float a = atan( p.y, p.x ) - spin;
	float seg = TAU / n;
	float id = floor( a / seg );
	float mid = ( id + 0.5 ) * seg + spin;
	vec2 dir = vec2( cos( mid ), sin( mid ) );

	float k = smoothstep( uScale * 0.5, uScale * 0.5 + 0.2, r );
	float facetVar = 0.5 + 0.5 * fract( id * 0.618 + 0.17 );
	vec2 off = dir * uAmt * 0.28 * k * facetVar / A;

	float disp = uColor * 0.6;
	vec3 col = vec3( C( mirrorUV( uv + off * ( 1.0 + disp ) ) ).r,
	                 C( mirrorUV( uv + off ) ).g,
	                 C( mirrorUV( uv + off * ( 1.0 - disp ) ) ).b );

	vec3 tint = hsv2rgb( vec3( fract( id / n + uHue ), 0.6, 1.0 ) );
	col = mix( col, col * tint * 1.5, uColor * 0.5 * k );

	float f = fract( a / seg );
	float d = min( f, 1.0 - f ) * seg * r;  // distance to the seam
	float seam = smoothstep( 0.004, 0.0, d ) * step( 0.02, uAmt ) * k;
	col += seam * 0.6;
	return vec4( col, C( uv ).a );
}

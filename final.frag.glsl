// Mixes the dry input with the effect result and hands back premultiplied colour to the host.
uniform sampler2D tCur;
uniform sampler2D tFx;
uniform float uMix;

in vec2 uv;
layout( location = 0 ) out vec4 fragColor;

void main()
{
	vec4 dry = textureLod( tCur, uv, 0.0 );
	vec4 wet = textureLod( tFx, uv, 0.0 );
	vec4 c = mix( dry, wet, uMix );
	fragColor = vec4( clamp( c.rgb, 0.0, 1.0 ) * c.a, c.a );
}

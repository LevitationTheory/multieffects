// Copies the host's (premultiplied) input into our own straight-alpha frame buffer.
uniform sampler2D InputTexture;
in vec2 uv;
layout( location = 0 ) out vec4 fragColor;

void main()
{
	vec4 c = textureLod( InputTexture, uv, 0.0 );
	if( c.a > 0.0 )
		c.rgb /= c.a;
	fragColor = vec4( clamp( c.rgb, 0.0, 1.0 ), c.a );
}

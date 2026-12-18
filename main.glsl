
void main()
{
	gState = vec4( 0.0 );
	vec4 r = effect( uv );
	fragColor = vec4( clamp( r.rgb, 0.0, 1.0 ), clamp( r.a, 0.0, 1.0 ) );
	fragState = gState;
}

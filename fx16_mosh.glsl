// MOSH - datamosh. The last result keeps being pushed along the video's motion in macroblocks (P-frame smear)
// and is only partly refreshed by the new picture. Press Refresh for a clean "I-frame".
// Amount: how long the old picture hangs on   Scale: block size   Detail: blockiness of the motion vectors
// Color: how much new picture leaks in   Speed: how fast blocks get refreshed   Flow Gain: motion strength
vec4 effect( vec2 uv )
{
	vec4 cur = C( uv );
	if( uSeed > 0.5 || uRefresh > 0.5 )
		return cur;

	float bs = 8.0 + uScale * 56.0;
	vec2 bid = floor( uv * uRes / bs );
	vec2 buv = ( bid + 0.5 ) * bs / uRes;

	float gain = 0.5 + uFlowGain * 10.0 + uAmt * 2.0;
	vec2 f = mix( FL( uv ), FL( buv ), uDetail ) * gain;

	vec4 prev = FB( uv - f );

	// blocks are refreshed at random, more often the less the old picture is meant to hang on
	float tick = floor( uT * 6.0 );
	float rr = ( 1.0 - uAmt ) * 0.08;
	float refresh = step( hash21( bid + tick * 1.31 ), rr );

	float leak = 0.004 + uColor * 0.12;
	vec4 outc = mix( prev, cur, leak );
	outc = mix( outc, cur, refresh );
	return outc;
}

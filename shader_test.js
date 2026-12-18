// Headless WebGL2 test harness for the MultiFX shaders.
//
// It compiles every effect with the same prelude/main the plugin uses (the plugin prepends
// "#version 410 core"; here we prepend the GLSL ES 3.00 equivalent), runs the same pass chain as
// the C++ plugin (copy -> optical flow -> effect (2 render targets) -> final mix) over a synthetic
// moving scene, and writes contact sheets of the results.
//
//   node tools/shader_test.js [outDir]
//
// Needs the Playwright that ships with Chromium (require('playwright')).
const fs = require( 'fs' );
const path = require( 'path' );
const { chromium } = require( 'playwright' );

const root = path.join( __dirname, '..' );
const shaderDir = path.join( root, 'shaders' );
const outDir = process.argv[ 2 ] || path.join( root, 'test_output' );
fs.mkdirSync( outDir, { recursive: true } );

const read = f => fs.readFileSync( path.join( shaderDir, f ), 'utf8' );
const effectFiles = fs.readdirSync( shaderDir ).filter( f => /^fx\d\d_.*\.glsl$/.test( f ) ).sort();
const sources = {
	vertex: read( 'vertex.glsl' ),
	prelude: read( 'prelude.glsl' ),
	main: read( 'main.glsl' ),
	copy: read( 'copy.frag.glsl' ),
	flow: read( 'flow.frag.glsl' ),
	final: read( 'final.frag.glsl' ),
	effects: effectFiles.map( f => ( { file: f, src: read( f ) } ) ),
};

const html = `<!doctype html><html><body style="margin:0;background:#222">
<canvas id="gl"></canvas><canvas id="in"></canvas>
</body></html>`;

async function pageMain( { sources, variants, frames, W, H } )
{
	const canvas = document.getElementById( 'gl' );
	canvas.width = W; canvas.height = H;
	document.getElementById( 'in' ).width = W; document.getElementById( 'in' ).height = H;
	const gl = canvas.getContext( 'webgl2', { preserveDrawingBuffer: true, premultipliedAlpha: false, antialias: false } );
	if( !gl ) return { error: 'no webgl2' };
	if( !gl.getExtension( 'EXT_color_buffer_float' ) ) return { error: 'no EXT_color_buffer_float' };
	gl.getExtension( 'OES_texture_float_linear' );

	const HDR = '#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2D;\n';
	const log = [];

	function compile( type, src, name )
	{
		const s = gl.createShader( type );
		gl.shaderSource( s, src );
		gl.compileShader( s );
		if( !gl.getShaderParameter( s, gl.COMPILE_STATUS ) )
		{
			log.push( name + ': ' + gl.getShaderInfoLog( s ) );
			return null;
		}
		return s;
	}
	function program( vsrc, fsrc, name )
	{
		const vs = compile( gl.VERTEX_SHADER, HDR + vsrc, name + ' (vertex)' );
		const fs = compile( gl.FRAGMENT_SHADER, HDR + fsrc, name );
		if( !vs || !fs ) return null;
		const p = gl.createProgram();
		gl.attachShader( p, vs );
		gl.attachShader( p, fs );
		gl.bindAttribLocation( p, 0, 'vPosition' );
		gl.bindAttribLocation( p, 1, 'vUV' );
		gl.linkProgram( p );
		if( !gl.getProgramParameter( p, gl.LINK_STATUS ) )
		{
			log.push( name + ' (link): ' + gl.getProgramInfoLog( p ) );
			return null;
		}
		p.uloc = {};
		return p;
	}
	function U( p, name )
	{
		if( !( name in p.uloc ) ) p.uloc[ name ] = gl.getUniformLocation( p, name );
		return p.uloc[ name ];
	}

	// full-screen quad with the same attribute layout as FFGLScreenQuad: location 0 = position, 1 = uv
	const vao = gl.createVertexArray();
	gl.bindVertexArray( vao );
	const vb = gl.createBuffer();
	gl.bindBuffer( gl.ARRAY_BUFFER, vb );
	gl.bufferData( gl.ARRAY_BUFFER, new Float32Array( [
		-1, -1, 0, 1, 0, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1 ] ), gl.STATIC_DRAW );
	gl.enableVertexAttribArray( 0 );
	gl.vertexAttribPointer( 0, 4, gl.FLOAT, false, 24, 0 );
	gl.enableVertexAttribArray( 1 );
	gl.vertexAttribPointer( 1, 2, gl.FLOAT, false, 24, 16 );

	function makeTex( w, h )
	{
		const t = gl.createTexture();
		gl.bindTexture( gl.TEXTURE_2D, t );
		gl.texImage2D( gl.TEXTURE_2D, 0, gl.RGBA16F, w, h, 0, gl.RGBA, gl.HALF_FLOAT, null );
		gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR );
		gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR );
		gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE );
		gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE );
		return t;
	}
	function makeRT( w, h, n )
	{
		const rt = { w, h, n, tex: [], fbo: gl.createFramebuffer() };
		gl.bindFramebuffer( gl.FRAMEBUFFER, rt.fbo );
		for( let i = 0; i < n; i++ )
		{
			const t = makeTex( w, h );
			gl.framebufferTexture2D( gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0 + i, gl.TEXTURE_2D, t, 0 );
			rt.tex.push( t );
		}
		gl.drawBuffers( [ gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1 ].slice( 0, n ) );
		if( gl.checkFramebufferStatus( gl.FRAMEBUFFER ) !== gl.FRAMEBUFFER_COMPLETE ) log.push( 'incomplete framebuffer' );
		gl.clearColor( 0, 0, 0, 0 );
		gl.clear( gl.COLOR_BUFFER_BIT );
		return rt;
	}
	function bindTex( unit, tex ) { gl.activeTexture( gl.TEXTURE0 + unit ); gl.bindTexture( gl.TEXTURE_2D, tex ); }
	function draw( rt ) // rt null -> canvas
	{
		gl.bindFramebuffer( gl.FRAMEBUFFER, rt ? rt.fbo : null );
		gl.viewport( 0, 0, rt ? rt.w : W, rt ? rt.h : H );
		gl.drawArrays( gl.TRIANGLE_STRIP, 0, 4 );
	}

	const prog = {
		copy: program( sources.vertex, sources.copy, 'copy' ),
		flow: program( sources.vertex, sources.flow, 'flow' ),
		final: program( sources.vertex, sources.final, 'final' ),
	};
	const fxProg = sources.effects.map( e => program( sources.vertex, sources.prelude + '\n' + e.src + '\n' + sources.main, e.file ) );

	// input scene -------------------------------------------------------------------------------------------
	const inC = document.getElementById( 'in' );
	const ctx = inC.getContext( '2d' );
	function scene( f )
	{
		const t = f / 30;
		ctx.setTransform( W / 640, 0, 0, H / 360, 0, 0 );
		const g = ctx.createLinearGradient( 0, 0, 640, 360 );
		g.addColorStop( 0, '#10224a' ); g.addColorStop( 0.5, '#6a2a6e' ); g.addColorStop( 1, '#e8863a' );
		ctx.fillStyle = g; ctx.fillRect( 0, 0, 640, 360 );
		for( let i = 0; i < 6; i++ )
		{
			ctx.fillStyle = `hsl(${ i * 55 + 20 } 80% ${ 40 + i * 6 }%)`;
			ctx.fillRect( 40 + i * 95, 230 + 25 * Math.sin( i + t * 0.5 ), 70, 90 );
		}
		ctx.save();
		ctx.translate( 320 + Math.cos( t * 1.7 ) * 170, 144 + Math.sin( t * 1.3 ) * 70 );
		const rg = ctx.createRadialGradient( 0, 0, 5, 0, 0, 70 );
		rg.addColorStop( 0, '#fffbe0' ); rg.addColorStop( 0.6, '#ffd24a' ); rg.addColorStop( 1, '#c8501e' );
		ctx.fillStyle = rg; ctx.beginPath(); ctx.arc( 0, 0, 70, 0, Math.PI * 2 ); ctx.fill();
		ctx.restore();
		ctx.strokeStyle = '#e8f6ff'; ctx.lineWidth = 6;
		ctx.beginPath(); ctx.moveTo( 30 + ( t * 40 ) % 60, 30 ); ctx.lineTo( 380, 120 ); ctx.lineTo( 560, 40 ); ctx.stroke();
		ctx.fillStyle = '#f4f4f4'; ctx.font = 'bold 76px sans-serif';
		ctx.fillText( 'MULTI', 60 + Math.sin( t ) * 20, 200 );
		ctx.fillStyle = '#0b0b0b'; ctx.fillRect( 470, 130, 120, 14 );
		ctx.fillStyle = '#7be0ff'; ctx.beginPath(); ctx.arc( 120, 90, 38, 0, Math.PI * 2 ); ctx.fill();
	}
	const inTex = gl.createTexture();

	const cur = [ makeRT( W, H, 1 ), makeRT( W, H, 1 ) ];
	const flowW = Math.round( W / 4 ), flowH = Math.round( H / 4 );
	const flow = [ makeRT( flowW, flowH, 1 ), makeRT( flowW, flowH, 1 ) ];
	const fx = [ makeRT( W, H, 2 ), makeRT( W, H, 2 ) ];

	const results = [];
	for( const variant of variants )
	{
		const tiles = [];
		for( let e = 0; e < fxProg.length; e++ )
		{
			// reset history for each effect (like switching the dropdown)
			for( const r of [ ...cur, ...flow, ...fx ] )
			{
				gl.bindFramebuffer( gl.FRAMEBUFFER, r.fbo );
				gl.clearColor( 0, 0, 0, 0 ); gl.clear( gl.COLOR_BUFFER_BIT );
			}
			const p = fxProg[ e ];
			if( !p ) { tiles.push( null ); continue; }
			let ci = 0, wi = 0, phase = 0;
			for( let f = 0; f < frames; f++ )
			{
				scene( f );
				gl.activeTexture( gl.TEXTURE0 );
				gl.bindTexture( gl.TEXTURE_2D, inTex );
				gl.pixelStorei( gl.UNPACK_FLIP_Y_WEBGL, true );
				gl.texImage2D( gl.TEXTURE_2D, 0, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, inC );
				gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR );
				gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR );
				gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE );
				gl.texParameteri( gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE );
				const seed = f === 0 ? 1 : 0;
				phase += ( 1 / 30 ) * variant.speed * 4;

				// 1. copy
				gl.useProgram( prog.copy );
				gl.uniform1i( U( prog.copy, 'InputTexture' ), 0 );
				gl.uniform2f( U( prog.copy, 'MaxUV' ), 1, 1 );
				bindTex( 0, inTex );
				draw( cur[ ci ] );

				// 2. flow
				const fprev = 1 - wi;
				gl.useProgram( prog.flow );
				gl.uniform1i( U( prog.flow, 'tCur' ), 0 );
				gl.uniform1i( U( prog.flow, 'tPrev' ), 1 );
				gl.uniform1i( U( prog.flow, 'tFlowPrev' ), 2 );
				gl.uniform2f( U( prog.flow, 'uRes' ), W, H );
				gl.uniform1f( U( prog.flow, 'uSeed' ), seed );
				gl.uniform2f( U( prog.flow, 'MaxUV' ), 1, 1 );
				bindTex( 0, cur[ ci ].tex[ 0 ] ); bindTex( 1, cur[ 1 - ci ].tex[ 0 ] ); bindTex( 2, flow[ fprev ].tex[ 0 ] );
				draw( flow[ wi ] );

				// 3. effect
				gl.useProgram( p );
				const names = [ 'tCur', 'tPrev', 'tFlow', 'tFb', 'tState' ];
				names.forEach( ( n, i ) => gl.uniform1i( U( p, n ), i ) );
				gl.uniform2f( U( p, 'MaxUV' ), 1, 1 );
				gl.uniform2f( U( p, 'uRes' ), W, H );
				gl.uniform1f( U( p, 'uT' ), phase );
				gl.uniform1f( U( p, 'uAmt' ), variant.amount );
				gl.uniform1f( U( p, 'uScale' ), variant.scale );
				gl.uniform1f( U( p, 'uDetail' ), variant.detail );
				gl.uniform1f( U( p, 'uAngle' ), variant.angle );
				gl.uniform1f( U( p, 'uHue' ), variant.hue );
				gl.uniform1f( U( p, 'uColor' ), variant.color );
				gl.uniform1f( U( p, 'uFlowGain' ), variant.flowGain );
				gl.uniform1f( U( p, 'uSeed' ), seed );
				gl.uniform1f( U( p, 'uRefresh' ), 0 );
				bindTex( 0, cur[ ci ].tex[ 0 ] ); bindTex( 1, cur[ 1 - ci ].tex[ 0 ] ); bindTex( 2, flow[ wi ].tex[ 0 ] );
				bindTex( 3, fx[ 1 - wi ].tex[ 0 ] ); bindTex( 4, fx[ 1 - wi ].tex[ 1 ] );
				draw( fx[ wi ] );

				// 4. final -> canvas
				gl.useProgram( prog.final );
				gl.uniform1i( U( prog.final, 'tCur' ), 0 );
				gl.uniform1i( U( prog.final, 'tFx' ), 1 );
				gl.uniform1f( U( prog.final, 'uMix' ), variant.mix );
				gl.uniform2f( U( prog.final, 'MaxUV' ), 1, 1 );
				bindTex( 0, cur[ ci ].tex[ 0 ] ); bindTex( 1, fx[ wi ].tex[ 0 ] );
				draw( null );

				ci = 1 - ci;
				wi = 1 - wi;
			}
			const err = gl.getError();
			if( err ) log.push( sources.effects[ e ].file + ' GL error ' + err );
			// read back a few stats to detect NaN / black / white output
			const px = new Uint8Array( W * H * 4 );
			gl.bindFramebuffer( gl.FRAMEBUFFER, null );
			gl.readPixels( 0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, px );
			let sum = 0, mn = 255, mx = 0;
			for( let i = 0; i < px.length; i += 4 ) { const l = ( px[ i ] + px[ i + 1 ] + px[ i + 2 ] ) / 3; sum += l; mn = Math.min( mn, l ); mx = Math.max( mx, l ); }
			tiles.push( { name: sources.effects[ e ].file, mean: sum / ( W * H ), min: mn, max: mx, url: canvas.toDataURL( 'image/png' ) } );
		}
		results.push( { variant: variant.name, tiles } );
	}
	return { log, results };
}

( async () =>
{
	const browser = await chromium.launch( { args: [ '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--use-gl=angle' ] } );
	const page = await browser.newPage( { viewport: { width: 700, height: 800 } } );
	page.on( 'console', m => console.log( '[page]', m.text() ) );
	await page.setContent( html );

	const base = { amount: 0.5, scale: 0.5, speed: 0.25, detail: 0.5, angle: 0.0, hue: 0.0, color: 0.5, flowGain: 0.5, mix: 1.0 };
	const variants = [
		{ name: 'default', ...base },
		{ name: 'alt', ...base, amount: 0.8, scale: 0.3, detail: 0.2, angle: 0.25, hue: 0.3, color: 0.85, flowGain: 0.8 },
		{ name: 'low', ...base, amount: 0.15, scale: 0.7, detail: 0.9, angle: 0.6, hue: 0.0, color: 0.1, flowGain: 0.2 },
		{ name: 'allzero', amount: 0, scale: 0, speed: 0, detail: 0, angle: 0, hue: 0, color: 0, flowGain: 0, mix: 1 },
		{ name: 'allone', amount: 1, scale: 1, speed: 1, detail: 1, angle: 1, hue: 1, color: 1, flowGain: 1, mix: 1 },
		{ name: 'half_mix', ...base, mix: 0.5 },
	];
	const only = process.env.VARIANTS ? process.env.VARIANTS.split( ',' ) : null;
	const chosen = only ? variants.filter( v => only.includes( v.name ) ) : variants;
	const frames = parseInt( process.env.FRAMES || '40', 10 );
	const RW = parseInt( process.env.RW || '640', 10 ), RH = parseInt( process.env.RH || '360', 10 );
	const res = await page.evaluate( pageMain, { sources, variants: chosen, frames, W: RW, H: RH } );
	if( res.error ) { console.log( 'ERROR:', res.error ); await browser.close(); process.exit( 2 ); }

	console.log( res.log.length ? 'SHADER LOG:\n' + res.log.join( '\n' ) : 'all shaders compiled and linked, no GL errors' );
	let bad = res.log.length;
	for( const r of res.results )
	{
		console.log( `\n== variant ${ r.variant }` );
		for( const t of r.tiles )
		{
			if( !t ) { console.log( '  (missing program)' ); bad++; continue; }
			const flag = ( t.max - t.min < 4 ) ? '  <-- flat image!' : '';
			if( flag ) bad++;
			console.log( `  ${ t.name.padEnd( 22 ) } mean ${ t.mean.toFixed( 1 ).padStart( 6 ) }  range ${ t.min.toFixed( 0 ) }-${ t.max.toFixed( 0 ) }${ flag }` );
		}
		// contact sheet: 5 columns
		const cols = 5, tw = 320, th = 180;
		const rows = Math.ceil( r.tiles.length / cols );
		const sheet = await page.evaluate( async ( { tiles, cols, tw, th, rows } ) =>
		{
			const c = document.createElement( 'canvas' ); c.width = cols * tw; c.height = rows * th;
			const x = c.getContext( '2d' ); x.fillStyle = '#000'; x.fillRect( 0, 0, c.width, c.height );
			for( let i = 0; i < tiles.length; i++ )
			{
				if( !tiles[ i ] ) continue;
				const img = new Image(); img.src = tiles[ i ].url; await img.decode();
				x.drawImage( img, ( i % cols ) * tw, Math.floor( i / cols ) * th, tw, th );
				x.fillStyle = '#fff'; x.font = '12px monospace'; x.shadowColor = '#000'; x.shadowBlur = 3;
				x.fillText( tiles[ i ].name.replace( '.glsl', '' ), ( i % cols ) * tw + 6, Math.floor( i / cols ) * th + 14 );
			}
			return c.toDataURL( 'image/png' );
		}, { tiles: r.tiles, cols, tw, th, rows } );
		fs.writeFileSync( path.join( outDir, `sheet_${ r.variant }.png` ), Buffer.from( sheet.split( ',' )[ 1 ], 'base64' ) );
	}
	console.log( `\ncontact sheets written to ${ outDir }` );
	await browser.close();
	process.exit( bad ? 1 : 0 );
} )();

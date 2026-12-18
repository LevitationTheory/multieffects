#pragma once
#include <FFGLSDK.h>
#include <chrono>

// MultiFX - one FFGL effect that hosts 25 different looks behind an "Effect" dropdown.
//
// Pass chain per frame (see MultiFX.cpp):
//   1. copy   host input texture  -> straight-alpha frame buffer ("cur"; the previous one is kept as "prev")
//   2. flow   Lucas-Kanade optical flow at 1/4 resolution (only when the selected effect needs it)
//   3. effect the selected effect's fragment program -> 2 render targets (colour + private state), ping-ponged
//   4. final  dry/wet mix, premultiply, write into the host's framebuffer
class MultiFX : public CFFGLPlugin
{
public:
	static const int kNumEffects = 25;

	MultiFX();
	~MultiFX() override;

	FFResult InitGL( const FFGLViewportStruct* vp ) override;
	FFResult ProcessOpenGL( ProcessOpenGLStruct* pGL ) override;
	FFResult DeInitGL() override;

	FFResult SetFloatParameter( unsigned int index, float value ) override;
	float GetFloatParameter( unsigned int index ) override;

private:
	// An offscreen target with 1 or 2 RGBA16F colour attachments and no depth buffer.
	struct RenderTarget
	{
		GLsizei w = 0, h = 0;
		int count = 0;
		GLuint fbo = 0;
		GLuint tex[ 2 ] = { 0, 0 };

		bool Create( GLsizei width, GLsizei height, int attachments );
		void Destroy();
		void Clear();
	};

	struct EffectProgram
	{
		ffglex::FFGLShader shader;
		bool tried  = false;
		bool usable = false;
	};

	bool CreateTargets( GLsizei width, GLsizei height );
	void DestroyTargets();
	EffectProgram& GetEffectProgram( int effect );
	void BindTexture( int unit, GLuint tex ) const;
	void DrawTo( const RenderTarget* target, GLsizei w, GLsizei h, GLuint hostFbo );

	float params[ 16 ];
	bool refreshPulse;

	ffglex::FFGLScreenQuad quad;
	ffglex::FFGLShader copyShader;
	ffglex::FFGLShader flowShader;
	ffglex::FFGLShader finalShader;
	EffectProgram effects[ kNumEffects ];

	RenderTarget cur[ 2 ];   // input frames: [ci] = this frame, [1-ci] = previous frame
	RenderTarget flow[ 2 ];  // optical flow, ping-ponged for temporal smoothing
	RenderTarget fx[ 2 ];    // effect output (attachment 0) and private state (attachment 1), ping-ponged
	GLsizei width, height;

	int ci;                  // index of the cur target written this frame
	int fw;                  // index of the flow target written this frame
	int xw;                  // index of the fx target written this frame
	int activeEffect;
	bool firstFrame;
	bool needSeed;           // clear feedback/state on the next frame
	bool flowWasComputed;

	double phase;            // animation phase driven by Speed
	bool haveLastTime;
	std::chrono::steady_clock::time_point lastTime;
};

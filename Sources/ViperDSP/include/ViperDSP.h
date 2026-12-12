#ifndef VIPER_DSP_H
#define VIPER_DSP_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ViperDSPEngine ViperDSPEngine;

typedef struct {
    // Master
    bool masterEnabled;
    bool bypass;

    // 1. Playback Gain Control (AGC)
    bool agcEnabled;
    int32_t agcStrength;        // 0: Slight, 1: Moderate, 2: Extreme
    float agcMaxGain;           // 1.0 .. 8.0 (linear gain multiplier)
    float agcThresholdDB;       // -6.0 .. 0.0 dB

    // 2. 10-Band FIREqualizer (31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k Hz)
    bool eqEnabled;
    float eqBands[10];          // -12.0 .. +12.0 dB

    // 3. Convolver (IRS Impulse Response)
    bool convolverEnabled;
    float convolverCrossChannel; // 0.0 .. 1.0 (0% .. 100%)
    float convolverMix;          // 0.0 .. 1.0 (default 1.0)

    // 4. Field Surround
    bool fieldSurroundEnabled;
    float fieldSurroundDepth;   // 0.0 .. 1.0 (Level 1..10 mapped)
    float fieldSurroundMid;     // 0.0 .. 1.0 (Mid Image strength)

    // 5. Differential Surround (Haas Effect)
    bool diffSurroundEnabled;
    float diffSurroundDelayMs;  // 1.0 .. 20.0 ms

    // 6. Headphone Surround+ (VHS+)
    bool vhsEnabled;
    int32_t vhsLevel;           // 1 .. 5

    // 7. Dynamic System
    bool dynamicSystemEnabled;
    int32_t dynamicDeviceType;  // 0: Extreme Headphone v2, 1: Common Earphone, 2: Dynamic In-Ear, 3: High-End Over-Ear, 4: Studio Monitor
    float dynamicBass;          // 0.0 .. 1.0 (0% .. 100%)

    // 8. ViPER Bass
    bool viperBassEnabled;
    int32_t viperBassMode;      // 0: Natural Bass, 1: Pure Bass+ (Harmonic + Punch), 2: Subwoofer (Clean Sub-Octave)
    float viperBassFreq;        // 30.0 .. 100.0 Hz (manual base frequency)
    float viperBassGainDB;      // 0.0 .. 18.0 dB
    bool viperBassAdaptive;     // Auto-track song's dominant bass frequency & adaptive gain leveling!

    // 9. ViPER Clarity
    bool viperClarityEnabled;
    int32_t viperClarityMode;   // 0: Natural, 1: OZone+ (BBE + Exciter), 2: XHiFi (Air + Reconstruction)
    float viperClarityGainDB;   // 0.0 .. 15.0 dB

    // 10. Acoustic Scene Fusion (Post-Dynamics Velvet Space: Car Cabin / Live Concert)
    int32_t acousticSceneMode;  // 0: Off, 1: Luxury Car Cabin (Burmester), 2: Live Concert Arena (Wide)
    float acousticSceneMix;     // 0.0 .. 1.0 (scene ambience depth)

    // 11. FET Amp Compressor (推力引擎), Tube Simulator (6N1J) & Auditory Protection (Cure Tech+)
    bool fetEnabled;
    float fetDrive;             // 0.0 .. 1.0 (clean multiband punch & amp density)

    bool tubeEnabled;
    float tubeWarmth;           // 0.0 .. 1.0

    bool cureEnabled;
    int32_t cureStrength;       // 0: Slight, 1: Moderate, 2: Extreme

    // 12. 360° Binaural Spatial Audio (HRTF ITD + Head Shadow ILD + Front/Back Pinna + Room)
    bool spatialEnabled;
    float spatialAzimuthDeg;    // -180.0 .. +180.0 (0 = Front, +90 = Right, ±180 = Back, -90 = Left)
    float spatialDistance;      // 0.0 (Close to ear) .. 1.0 (Far room externalization)
    float spatialSpreadDeg;     // 0.0 (Point source) .. 120.0 (Wide stereo stage)
    float spatialRoomAmount;    // 0.0 .. 1.0 (Binaural room reflections)

    // 13. Master Gate (Output Gain, Balance, Brickwall Limiter)
    float outputGainDB;         // -12.0 .. +6.0 dB
    float channelBalance;       // -1.0 (Left) .. 0.0 (Center) .. +1.0 (Right)
    float outputLimitDB;        // -6.0 .. -0.1 dB (default -1.0 dB for AirPods AAC zero-clip!)
} ViperDSPParams;

typedef struct {
    float inputPeakL;
    float inputPeakR;
    float outputPeakL;
    float outputPeakR;
    float gainReductionDB;      // Negative value (e.g., -1.5 dB when limiting)
    float adaptiveBassFreqHz;   // Live tracked dominant bass frequency (36..96 Hz)
    float adaptiveBassGainDB;   // Live applied adaptive bass gain (dB)
} ViperDSPMeters;

ViperDSPEngine* viper_dsp_create(double sampleRate);
void viper_dsp_destroy(ViperDSPEngine* engine);
void viper_dsp_set_sample_rate(ViperDSPEngine* engine, double sampleRate);
void viper_dsp_reset(ViperDSPEngine* engine);

// Thread-safe parameter update from UI thread
void viper_dsp_set_params(ViperDSPEngine* engine, const ViperDSPParams* params);

// Load stereo impulse response samples (deinterleaved float arrays of length frameCount).
// Safe to call from main/background thread while audio is running (lock-free atomic swap).
void viper_dsp_set_impulse_response(
    ViperDSPEngine* engine,
    const float* irLeft,
    const float* irRight,
    int32_t frameCount
);
void viper_dsp_clear_impulse_response(ViperDSPEngine* engine);

// Real-time audio processing (interleaved or planar float32 stereo).
// Zero heap allocations, zero locks.
void viper_dsp_process_planar(
    ViperDSPEngine* engine,
    const float* inL,
    const float* inR,
    float* outL,
    float* outR,
    int32_t frameCount
);

// Thread-safe meter readout for UI (~30-60 fps)
ViperDSPMeters viper_dsp_get_meters(ViperDSPEngine* engine);

#ifdef __cplusplus
}
#endif

#endif // VIPER_DSP_H

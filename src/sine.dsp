import("stdfaust.lib");

// Notes are triggered when gate is set to 1. JS will set the gate to 0 shortly after to prepare for the next note. The dur argument should decide the length of the sounding note.

voice(id) = (synth(freq)) <: _,_
with {
    freq         = hslider("v%id/freq", 440, 20, 5000, 0.01);
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) : si.smoo;
    gate         = button("v%id/gate");
    dur          = hslider("v%id/dur", 0.5, 0.0, 3600.0, 0.01);

    trigger = gate > gate';
    env_trig = ba.countdown(ba.sec2samp(dur), trigger) > 0;

    env     = en.asr(0.05, 1.0, 0.1, env_trig);

    synth(f) = (gain * env * os.oscsin(freq)) : control(env);
};

process = par(i, 16, voice(i)) :> _, _;
import("stdfaust.lib");

// Notes are triggered when nid changes. JS increments nid (mod 1024) once per note, so no gate reset is needed. The dur argument decides the length of the sounding note.

voice(id) = (synth(freq)) <: _,_
with {
    freq         = hslider("v%id/freq", 440, 20, 5000, 0.01);
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) : si.smoo;
    nid          = hslider("v%id/nid", 0, 0, 1023, 1);
    dur          = hslider("v%id/dur", 0.5, 0.0, 3600.0, 0.01);

    trigger = nid != nid';
    env_trig = ba.countdown(ba.sec2samp(dur), trigger) > 0;

    env = en.asr(0.05, 1.0, 0.1, env_trig) * gain;
    isactive = env > 0.0001;
    
    synth(f) = enable(os.oscsin(freq), isactive) * env;
};

process = par(i, 16, voice(i)) :> _, _;

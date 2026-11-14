import("stdfaust.lib");

// Notes are triggered when gate is set to 1. JS will set the gate to 0 shortly after to prepare for the next note. The dur argument should decide the length of the sounding note.

freqoffset = 7.81;
feedback   = 0.5;

voice(id) = (synth(freq), synth(freq + freqoffset)) : par(i, 2, echo)
with {
    freq         = hslider("v%id/freq", 440, 20, 5000, 0.01);
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) : si.smoo;
    nid          = hslider("v%id/nid", 0, 0, 1023, 1);
    // dur          = hslider("v%id/dur", 0.5, 0.0, 3600.0, 0.01);
    delayms = hslider("v%id/delay", 150, 50, 1000, 5);

    trigger = nid != nid';
    env     = (en.ar(0.05, 0.5, trigger)^20) * gain;

    phase(f)      = os.hs_phasor(1.0, f, trigger);
    sinosc(f, pm) = sin(2*ma.PI*phase(f) + pm);
    fm            = sinosc(2*freq, 0);

    isactive = env > 0.0001;

    synth(f) = enable((env * (fm + sinosc(f, env*fm))), isactive);

    echo = + ~ (@(ba.sec2samp(delayms / 1000) - 1) * feedback);
};

process = par(i, 4, voice(i)) :> _, _;

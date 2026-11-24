import("stdfaust.lib");

// Notes are triggered when nid changes. JS sets nid = epoch * 1024 + counter (counter mod 1024),
// The dur argument decides the length of the sounding note.
//
// Stop-all via epochs: JS bumps the global "epoch" immediately on stop. A note only triggers
// if the epoch packed in its nid matches the global one, so notes scheduled before the stop are
// ignored. A sounding note is released as soon as the global epoch differs from the one it started with.

freqoffset = 7.81;
feedback   = 0.5;

epoch = hslider("epoch", 0, 0, 255, 1);

voice(id) =  synth(freq), synth(freq + freqoffset), djembe :> par(i, 2, echo) 
with {
    freq         = hslider("v%id/freq", 440, 20, 5000, 0.01);
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) : si.smoo;
    nid          = hslider("v%id/nid", 0, 0, 2000, 1);   // 256 epochs * 1024
    // dur          = hslider("v%id/dur", 0.5, 0.0, 3600.0, 0.01);
    delayms = hslider("v%id/delay", 150, 50, 1000, 5);

    nepoch = int(nid / 1024);
    trigger = (nid != nid') & (nepoch == epoch);
    env     = (en.ar(0.05, 0.5, trigger)^20) * gain * 0.7;

    phase(f)      = os.hs_phasor(1.0, f, trigger);
    sinosc(f, pm) = sin(2*ma.PI*phase(f) + pm);
    fm            = sinosc(2*freq, 0);

    isactive = env > 0.0001;

    synth(f) = enable((env * (fm + sinosc(f, env*fm))), isactive);

    djembe = enable(pm.djembe(freq, 0, 0.8, 4, trigger) * env, isactive) <: _, _;

    echo = + ~ (@(ba.sec2samp(delayms / 1000) - 1) * feedback);
};

process = par(i, 4, voice(i)) :> _, _;

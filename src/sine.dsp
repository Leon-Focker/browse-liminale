import("stdfaust.lib");

// Notes are triggered when nid changes. JS sets nid = epoch * 1024 + counter (counter mod 1024),
// The dur argument decides the length of the sounding note.
//
// Stop-all via epochs: JS bumps the global "epoch" immediately on stop. A note only triggers
// if the epoch packed in its nid matches the global one, so notes scheduled before the stop are
// ignored. A sounding note is released as soon as the global epoch differs from the one it started with.

epoch = hslider("epoch", 0, 0, 255, 1);

voice(id) = (synth(freq)) <: _,_
with {
    freq         = hslider("v%id/freq", 440, 20, 5000, 0.01);
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) / 16 : si.smoo;
    nid          = hslider("v%id/nid", 0, 0, 262143, 1);   // 256 epochs * 1024
    dur          = hslider("v%id/dur", 0.5, 0.0, 3600.0, 0.01);

    nepoch = int(nid / 1024);
    trigger = (nid != nid') & (nepoch == epoch);
    ne = nepoch : ba.sAndH(trigger);
    alive = ne == epoch;
    env_trig = (ba.countdown(ba.sec2samp(dur), trigger) > 0)  & alive;

    env = en.asr(0.05, 1.0, 0.1, env_trig) * gain;
    isactive = env > 0.0001;
    
    synth(f) = enable(os.oscsin(freq), isactive) * env;
};

process = par(i, 16, voice(i)) :> _, _;

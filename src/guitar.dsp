// pm = library("physmodels.lib");
// ba = library("basics.lib");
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
    freq         = hslider("v%id/freq", 440, 20, 5000, 0.01) / 2;
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) * 2 : si.smoo;
    nid          = hslider("v%id/nid", 0, 0, 262143, 1);   // 256 epochs * 1024
    dur          = hslider("v%id/dur", 0.5, 0.0, 3600.0, 0.01);

    nepoch = int(nid / 1024);
    trigger = (nid != nid') & (nepoch == epoch);
    env     = en.ar(0, 1, trigger) * gain;
    
    isactive = env > 0.0001;

    pluckpos = (no.noise + 1 ) / 20 + 0.2 : ba.sAndH(trigger); 
    len = pm.f2l(freq);

    nylon = pm.nylonGuitar(len, pluckpos, gain, trigger);
    guitar = pm.guitar(len, pluckpos, gain, trigger);

    synth(f) = enable((guitar + nylon), isactive) * env;
};

process = par(i, 2, voice(i)) :> _, _;

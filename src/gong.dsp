// Simplified and adapted glassHarmonica from Romain Michons Synthesis Tool Kit 4.3 (MIT style license);

import("instruments.lib");
import("stdfaust.lib");

// Notes are triggered when nid changes. JS sets nid = epoch * 1024 + counter (counter mod 1024),
// The dur argument decides the length of the sounding note.
//
// Stop-all via epochs: JS bumps the global "epoch" immediately on stop. A note only triggers
// if the epoch packed in its nid matches the global one, so notes scheduled before the stop are
// ignored. A sounding note is released as soon as the global epoch differs from the one it started with.

epoch = hslider("epoch", 0, 0, 255, 1);

voice(id) = synth <: _,_
with {
    freq     = hslider("v%id/freq", 440, 20, 5000, 0.01) / 2;
    gain     = hslider("v%id/gain", 0.5, 0, 1, 0.01) : si.smoo;
    nid      = hslider("v%id/nid", 0, 0, 262143, 1);   // 256 epochs * 1024
    delayms  = hslider("v%id/delay", 500, 10, 1500, 0.01) * 3; // seconds between repeated hits
    
    maxrep = 8;
    nrep = gain * maxrep : round;
    strike = 0.01;

    nepoch   = int(nid / 1024);
    trigger  = (nid != nid') & (nepoch == epoch);
    ne       = nepoch : ba.sAndH(trigger);
    alive    = ne == epoch;

    period = max(1, int(ba.sec2samp(delayms/1000)));
    last   = nrep*period;
    since  = (\(x).(select2(trigger, min(x+1, last+1) * (x > 0), 1))) ~ _;
    repeat = (since > 0) & (since < last+1) & (since % period == 0) & alive;
    hit    = trigger | repeat;

    lp = en.ar(delayms/1000 * maxrep, 1, trigger) ^ 2 * 500 + 10;

    // voice stays on for the note plus its ring-out, and is cut when the epoch changes
    isactive = 1; //(ba.countdown(ba.sec2samp(dur + tail), trigger) > 0) & alive;

    modes(0) = 1.0;
    modes(1) = 2.32;
    modes(2) = 4.25;
    modes(3) = 6.63;
    modes(4) = 9.38;

    radius = 1 - ma.PI*32/ma.SR;

    exc = (hit : fi.pole(ba.tau2pole(strike))) : fi.lowpass(1, lp);

    resonance(i) = (+(exc)
      : de.delay(4096, ma.SR/freq/modes(i))
      : *(pow(0.999, i+1))
      : bandPass(freq*modes(i), radius)) ~ _;

    glass = sum(i, 5, resonance(i)) * 4 : co.FFcompressor_N_chan(co.ratio2strength(3), -24, 0.01, 0.5, 3, 0, 1, _, 1) : *(4);
    synth = enable(glass, isactive);
};

process = par(i, 2, voice(i)) :> _, _;

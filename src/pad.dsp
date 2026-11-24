import("stdfaust.lib");

// Notes are triggered when nid changes. JS sets nid = epoch * 1024 + counter (counter mod 1024),
// The dur argument decides the length of the sounding note.
//
// Stop-all via epochs: JS bumps the global "epoch" immediately on stop. A note only triggers
// if the epoch packed in its nid matches the global one, so notes scheduled before the stop are
// ignored. A sounding note is released as soon as the global epoch differs from the one it started with.

nfiles = 29;
files = soundfile("son[url:{
'sndfiles/BASIC_03.mp3';'sndfiles/BASIC_04.mp3';'sndfiles/BASIC_05.mp3';'sndfiles/BASIC_06.mp3';'sndfiles/BASIC_07.mp3';
'sndfiles/BASIC_08.mp3';'sndfiles/BASIC_09.mp3';'sndfiles/BASIC_10.mp3';'sndfiles/BASIC_11.mp3';'sndfiles/BASIC_13.mp3';
'sndfiles/BASIC_14.mp3';'sndfiles/BASIC_15.mp3';'sndfiles/BASIC_16.mp3';'sndfiles/BASIC_17.mp3';'sndfiles/BASIC_18.mp3';
'sndfiles/BASIC_19.mp3';'sndfiles/BASIC_20.mp3';'sndfiles/BASIC_21.mp3';'sndfiles/BASIC_22.mp3';'sndfiles/BASIC_23.mp3';
'sndfiles/DOUBLE_01.mp3';'sndfiles/DOUBLE_03.mp3';'sndfiles/DOUBLE_04.mp3';'sndfiles/DOUBLE_05.mp3';'sndfiles/DOUBLE_06.mp3';
'sndfiles/DOUBLE_07.mp3';'sndfiles/DOUBLE_08.mp3';'sndfiles/DOUBLE_09.mp3';'sndfiles/DOUBLE_10.mp3'
}]", 2);

epoch = hslider("epoch", 0, 0, 255, 1);

voice(id) = synth(freq) : _,_
with {
    freq         = hslider("v%id/freq", 200, 20, 1230, 10) / 2;
    gain         = hslider("v%id/gain", 0.5, 0, 1, 0.01) : si.smoo;
    nid          = hslider("v%id/nid", 0, 0, 262143, 1);   // 256 epochs * 1024
    dur          = hslider("v%id/dur", 15, 0.0, 36.0, 0.01);
    harmonics    = 3;

    ampmult(i) = ba.take(i + 1, (0.5, 0.4, 0.25));
    freqoffset = 7.81;

    nepoch = int(nid / 1024);
    trigger = (nid != nid') & (nepoch == epoch);
    ne = nepoch : ba.sAndH(trigger);
    alive = ne == epoch;
    minfadeindur = 6;
    minfadeoutdur = 2;
    fadeindur = min(max(dur * 0.1, minfadeindur), dur * 0.49);
    fadeoutdur = min(max(dur * 0.08, minfadeoutdur), dur * 0.49);

    // harmonics get their own env, because they start later but end together (env on sum), so no dur arg.
    ampenv(tr) = en.asr(fadeindur, 1.0, fadeoutdur, env_trig)
    with {
        env_trig = (ba.countdown(ba.sec2samp(dur - fadeoutdur), tr) > 0) & alive;
    };

    amp_mult(f) = (2 - log(f / 55.0) / log(1200.0 / 55.0)) / 2;

    // envelope with asr, x from 0 to 1 (times dur).
    filterenvnorm(tr) = ((startval + (1 - startval) * rise) * (endval + (1 - endval) * fall)) ^ expt
    with {
        startval = 1.0;
        endval = 0.0;
        att = 0.3;
        rel = 0.9;
        expt = 3;
        pos  = min(1, ba.countup(ba.sec2samp(dur), tr) / ba.sec2samp(dur));
        rise = min(1, pos / att);
        fall = 1 - max(0, (pos - rel) / (1 - rel));
    };

    // Sine Oscs
    sine(f, a) = os.osc(f) * a / 60 * ampenv(1);
    sines(f) = par(i, harmonics, par(c, 2, sine((1 + i) * f + c * freqoffset, ampmult(i)))) :> _, _;

    // Sampler: list the files as parts (hardcoded)
    part = (no.noise + 1) / 2 * nfiles : int : min(nfiles - 1) : ba.sAndH(trigger);
    sound_freq = 440;
    srt(f) = f / sound_freq;

    // Sampler with ping-pong (forward, backward, forward, ...), restarted on tr.
    // Position is kept as integer index + fraction, so float32 precision doesn't degrade.
    sound(f, tr) = pingpong
    with {
        len = part, 0 : files : _, si.block(outputs(files) - 1);

        // playback rate split into integer and fractional part
        r  = srt(f);
        ri = int(r);
        rf = r - ri;

        // state: (integer index in [0, 2*len), fraction in [0, 1)), reset to 0 on tr
        step(n0, fr0) = int(n2 * (1 - tr)), fr2 * (1 - tr)
        with {
            s   = fr0 + rf;
            cy  = int(s);                          // carry: 0 or 1
            fr2 = s - cy;
            n2  = (int(n0) + ri + cy) % (2 * len);
        };
        nf    = step ~ si.bus(2);
        n     = nf : _, !;
        ph_fr = nf : !, _;

        // fold into forward/backward read position (integer part + fraction)
        fwd  = n < len;
        frac = ph_fr > 0;
        i    = select2(fwd, (2 * len - n) - frac, n);
        fr   = select2(fwd, select2(frac, 0, 1 - ph_fr), ph_fr);

        rd(j) = part, min(j, len - 1) : files : si.block(2), si.bus(outputs(files) - 2);
        lerp = *(1 - fr), *(fr) :> _;
        pingpong = rd(i), rd(i + 1) : ro.interleave(2, 2) : par(c, 2, lerp);
    };

    harmonic(f, i) = sound(f * (1 + i), tr) : par(c, 2, filter(f) : *(ampmult(i)) : *(henv))
    with {
        tr    = trigger@(int(ba.sec2samp(2 * i)));
        henv  = ampenv(tr);

        filtermult = 20 + (-0.032 * f) + (0.0000128 * f * f);
        lowestfreq = f / 2;
        highestfreq = f * filtermult;
        k = hslider("filter-f", 440, 20, 2000, 0.01);
        filterenv = filterenvnorm(tr) * (highestfreq - lowestfreq) + lowestfreq;
        filter(f) = ve.moogLadder(log10(filterenv/20)/3, 0);
    };

    sampler(f) = par(i, harmonics, harmonic(f, i)) :> _, _;

    ampenvmain = ampenv(trigger) * gain * amp_mult(freq);

    isactive = ampenvmain > 0.001;

    synth(f) = (sampler(f), (sines(f) <: _, _) :> _, _ : par(i, 2, *(ampenvmain))) : par(i, 2, enable(_, isactive));
};

process = par(i, 8, voice(i)) :> _, _;

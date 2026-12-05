// import("stdfaust.lib");

// // Note parameters
// dur = 0;
// gain = 1;
// nid = hslider("v%id/nid", 0, 0, 2000, 1);

// // rain parameters
// lof = hslider("lof", 2000, 20, 2000, 1); // Lopass
// bandpass_freq = hslider("band", 1100, 200, 2900, 1); // intensity
// bandpass_q = hslider("q", 0.2, 0.1, 0.45, 0.01); // Thick/Thin
// noise_level = hslider("noise", 0.4, 0, 1, 0.01); // Wet of white noise

// nr_saws = 20;
// freq_offset = 2.2;
// amt = 2;
// droplet_lfo = no.lfnoise(0.2);
// drop_rate = (droplet_lfo + 1) * 33 + 17;

// trigger = nid != nid';

// noise = no.noise; 
// freq(f, i) = f * 2 ^ (i * freq_offset / 12);
// phPM(f) = 2 * ma.frac(os.phasor(1, f) + amt * noise) - 1;
// ssaw = par(i, nr_saws, phPM(freq(drop_rate, i)) / nr_saws ) :> _, _;

// noise_lfo = no.lfnoise(0.2);
// bg_noise = (no.noise * 0.25 + no.pink_noise) * (noise_level + noise_lfo * 0.25) * 0.5 <: _, _;

// bandpass = ve.bandpass2Matched(bandpass_freq, bandpass_q);
// lo = fi.lowpass(1, lof);

// add(l1, r1, l2, r2) = l1 + l2, r1 + r2;

// process =  ssaw, bg_noise : add : par(i, 2, bandpass : lo);

import("stdfaust.lib");

epoch = hslider("epoch", 0, 0, 255, 1);
gain = hslider("v0/gain", 0.5, 0, 1, 0.01) : si.smoo;
nid = hslider("v0/nid", 0, 0, 262143, 1);   // 256 epochs * 1024
dur = hslider("v0/dur", 10, 0.0, 36.0, 0.01);
int_lfo = (no.lfnoise(0.3) + 1) / 16;
intensity = gain + int_lfo : max(0) : min(1);
att = 0.45; // factor of dur
rel = 0.45; // factor of dur
amp = hslider("v0/amp", 1, 0, 1, 1) * 0.3;

nepoch = int(nid / 1024);
trigger = (nid != nid') & (nepoch == epoch);
ne = nepoch : ba.sAndH(trigger);
alive = ne == epoch;
env_trig = (ba.countdown(ba.sec2samp(dur * (1 - rel)), trigger) > 0) & alive;

env = en.asr(att * dur, 1.0, rel * dur, env_trig);
is_active = env * amp > 0.0001;

// automated rain parameters
lof = env * (1500 + 1000 * intensity); // Lopass
bandpass_freq = intensity * 2500 + 400; // intensity
bandpass_q = (1 - intensity) * 0.2 + 0.1; // Thick/Thin
noise_level = 0.4; // Wet of white noise

nr_saws = 28; // multiple of 2
freq_offset = 2.2;
amt = 2;
droplet_lfo = no.lfnoise(0.35);
drop_rate = (droplet_lfo + 1) * 33 + 17;

noise = no.noise; 
freq(f, i) = f * 2 ^ (i * freq_offset / 12);
phPM(f) = 2 * ma.frac(os.phasor(1, f) + amt * noise) - 1;
ssaw = par(i, nr_saws, phPM(freq(drop_rate, i)) / nr_saws ) :> _, _;

noise_lfo = no.lfnoise(0.2);
bg_noise = (no.noise * 0.25 + no.pink_noise) * (noise_level + noise_lfo * 0.25) * 0.5 <: _, _;

sample = soundfile("sound[url:{'sndfiles/rain.mp3'}]", 2);
loop = so.loop(sample, 0) : par(i, 2, *((2 - noise_lfo) / 8 + 0.25));

bandpass = ve.bandpass2Matched(bandpass_freq, bandpass_q);
lo = fi.lowpass(1, lof);

add(l1, r1, l2, r2) = l1 + l2, r1 + r2;

mix = 0.25;
stereo(l, r) = l*(1-mix) + r*mix, l*mix + r*(1-mix);

rain = ssaw, bg_noise : add, loop : add : par(i, 2, bandpass : lo : *(env * amp));

process = rain : stereo : par(i, 2, enable(_, is_active));

import("stdfaust.lib");


freq = hslider("freq", 440, 20, 5000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

freqoffset = 7.81;
// delayseconds = hslider("delay", 0.15, 0.05, 0.4, 0.05);
// sample and hold delay time:
delayseconds = hslider("delay", 0.15, 0.05, 0.4, 0.001) : ba.sAndH(trigger);
feedback   = 0.5;
dur        = 0.5;

trigger = gate > gate';
env = en.ar(0.005, 0.5, trigger)^20;

phase(f) = os.hs_phasor(1.0, f, trigger);
sinosc(f, pm) = sin(2*ma.PI*phase(f) + pm);
fm = sinosc(2*freq, 0);

synth(f) = env * (fm + sinosc(f, env*fm));

echo = + ~ (@(ba.sec2samp(delayseconds) - 1) * (feedback));

process = (synth(freq), synth(freq + freqoffset)) : par(i, 2, echo);

effect = _,_;
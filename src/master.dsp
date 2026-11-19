import("stdfaust.lib");

reverbWet = 0.3;

rev = _, _ : re.jpverb(1.8, 0.4, 0.8, 0.8, 0.3, 0.4, 0.9, 0.8, 0.7, 500, 4000); // re.dattorro_rev(50, 0.5, 0.6, 0.5, 0.6, 0.4, 0.8, 0.3);
reverb = ef.dryWetMixer(reverbWet, rev);

thresh = -20;
att = 0.03;
rel = 0.04;

comp = _, _ : co.FFcompressor_N_chan(0.5, thresh, att, rel, 6, 0, 1, _, 2);
limiter = _, _ : co.FFcompressor_N_chan(1, -2, 0, 0.3, 3, 0, 1, _, 2);
clipper =  _, _ :par(i, 2, ma.tanh);

process = _, _ : comp : reverb : clipper;

// API FOR DSP CODE
//
// Each instrument is ONE mono Faust node that contains all voices (par in the DSP).
// Poly MIDI nodes do automatic voice scheduling but don't allow per-voice parameters,
// so voices are assigned here in JS and addressed by parameter path (/<name>/v<N>_<param>).

// Array that maps idx to name of the instrument and its number of voices (must match the dsp code).
const INSTRUMENTS = [
    { name: "sine", voices: 16 },
    { name: "pluck", voices: 4 },
    // { name: "pad",  voices: 8 },
];

const allInstrumentNodes = {};

const AudioCtx = window.AudioContext || window.webkitAudioContext;
const audioContext = new AudioCtx({ latencyHint: "interactive" });
window.audioContext = audioContext;

// Play one note on an instrument.
// inst: index in INSTRUMENTS
// params: per-note controls, e.g. { delay: 0.3 }
window.playNote = (inst, freq, gain = 0.5, dur_ms = 500, params = {}) => {
    const { name } = INSTRUMENTS[inst];
    const instrument = allInstrumentNodes[name];
    if (!instrument) return;

    // find Voice that finishe(s/d) first.
    const now = performance.now();
    const busyUntil = instrument.busyUntil;
    const voice_nr = busyUntil.indexOf(Math.min(...busyUntil));
    busyUntil[voice_nr] = now + dur_ms;

    const param = `/${name}/v${voice_nr}`;
    instrument.node.setParamValue(`${param}_freq`, freq);
    instrument.node.setParamValue(`${param}_dur`, dur_ms / 1000);
    instrument.node.setParamValue(`${param}_gain`, gain);
    for (const [k, val] of Object.entries(params))
        instrument.node.setParamValue(`${param}_${k}`, val);
    instrument.node.setParamValue(`${param}_gate`, 1);   // always last

    // gate is only a trigger pulse: reset it after 10 ms
    setTimeout(() => instrument.node.setParamValue(`${param}_gate`, 0), 10);
};

// Set the gain of all voices to 0 and mark them as free.
// The next note sets its own gain again.
window.muteAll = () => {
    for (const [name, instrument] of Object.entries(allInstrumentNodes)) {
        instrument.busyUntil.fill(0);
        instrument.busyUntil.forEach((_, v) =>
            instrument.node.setParamValue(`/${name}/v${v}_gain`, 0));
    }
};

// Resolves when all nodes are ready.
window.dspReady = (async () => {
    const { createFaustNode } = await import("./create-node.js");
    for (const { name, voices } of INSTRUMENTS) {
        const { faustNode } = await createFaustNode(audioContext, name, 0, false, 512, `./${name}`);
        if (!faustNode) throw new Error(`Faust DSP not compiled: ${name}`);
        faustNode.connect(audioContext.destination);
        allInstrumentNodes[name] = { node: faustNode, busyUntil: new Array(voices).fill(0) };
    }
    window.allInstrumentNodes = allInstrumentNodes;   // for console debugging
})();

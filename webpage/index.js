// API FOR DSP CODE AND LISP
//
// Each instrument is ONE mono Faust node that contains all voices (par in the DSP).
// Poly MIDI nodes do automatic voice scheduling but don't allow per-voice parameters,
// so voices are assigned here in JS and addressed by parameter path (/<name>/v<N>_<param>).

var LISP_PACKAGE = 'liminale';
const TICK_MS = 100;
const LOOKAHEAD_MS = 500;

// Array that maps idx to name of the instrument and its number of voices (must match the dsp code).
const INSTRUMENTS = [
    { name: "sine", voices: 16 },
    { name: "pluck", voices: 4 },
    { name: "pad", voices: 8 }
    // { name: "pad",  voices: 8 },
];

const allInstrumentNodes = {};

const AudioCtx = window.AudioContext || window.webkitAudioContext;
const audioContext = new AudioCtx({ latencyHint: "playback" });
window.audioContext = audioContext;

// Play one note on an instrument.
// inst: index in INSTRUMENTS
// params: per-note controls, e.g. { delay: 0.3 }
window.playNote = (inst, freq, gain = 0.5, dur_ms = 500, params = {}) => {
    if (!INSTRUMENTS[inst]) return;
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


// LISP API CODE

let resolveLisp;
const lispReady = new Promise(r => resolveLisp = r);

// Module is the Interface for the JS Runtime of the Lisp App.
// When the app has finished loading, this activates the start button.
var Module = {
    stdin: function () { return null; },
    onRuntimeInitialized: function () {
	document.getElementById('submit-seed').disabled = false;
	generateNotes = Module.cwrap('generate_notes', 'number', ['number']);
	notesBuffer   = Module.cwrap('notes_buffer', 'number', []);
	resolveLisp();
    }
};

let ctx = null;
let generateNotes, notesBuffer;

let tickTimer = null;
let t0 = 0;

function ensureAudio() {
    ctx = window.audioContext;
    if (ctx.state === 'suspended') ctx.resume();
}

// Read n notes from the C buffer and schedule them.
// playNote() is defined in index.js.
function playBatch(n, baseTime) {
    if (n === 0) return;
    const p = notesBuffer() / 8;
    const arr = Module.HEAPF64.slice(p, p + n * 6);
    for (let i = 0; i < arr.length; i += 6) {
	const wait = Math.max(0, (baseTime + arr[i + 1] / 1000 - ctx.currentTime) * 1000);
	const [inst, dur, freq, vel, del] = [arr[i], arr[i + 2], arr[i + 3], arr[i + 4], arr[i + 5]];
	setTimeout(() => playNote(inst, freq, vel / 3, dur, {delay: del} ), wait);
	// setTimeout(() => playNote(1, freq, vel * 0.1, dur, {delay: del} ), wait);
	setTimeout(() => visNote(dur/1000), wait);
    }
}

function tick() {
    try {
	const horizonMs = Math.floor((ctx.currentTime - t0) * 1000 + LOOKAHEAD_MS);
	//playBatch(generateNotes(horizonMs), t0);
	playNote(0, 220 + Math.random()*400, 0.2, 400);
    } catch (e) {
	console.error(e);
	stopLiminale();
    }
}

function startLiminale() {
    // already running
    if (tickTimer !== null) return;
    ensureAudio();
    // Module.ccall('eval_lisp', null, ['string'],
    //              ['(' + LISP_PACKAGE + '::js-start-loop)']);
    
    t0 = ctx.currentTime;
    tick();
    tickTimer = setInterval(tick, TICK_MS);
}

function stopLiminale() {
    clearInterval(tickTimer);
    tickTimer = null;
    muteAll();
}

// function setLiminaleSeed(seed) {
//     Module.ccall('eval_lisp', null, ['string'],
// 		 ['(' + LISP_PACKAGE + '::js-set-seed ' + seed + ')']);
// }

// EOF index.js

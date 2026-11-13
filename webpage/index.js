// API FOR DSP CODE AND LISP
//
// Each instrument is ONE mono Faust node that contains all voices (par in the DSP).
// Poly MIDI nodes do automatic voice scheduling but don't allow per-voice parameters,
// so voices are assigned here in JS and addressed by parameter path (/<name>/v<N>_<param>).
//
// Instruments are faust2wam plugins, expected at ./<name>/index.js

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

// initializeWamHost is exported by the WAM SDK (not by the generated host/ demo page).
const WAM_HOST_URL = './sdk/index.js';

// false: set parameters directly on the underlying Faust node (immediate, in call order,
//        no ParamMgr overhead). true: go through the WAM ParamMgr.
const USE_PARAMMGR = false;

const allInstrumentNodes = {};

const AudioCtx = window.AudioContext || window.webkitAudioContext;
const audioContext = new AudioCtx({ latencyHint: "playback" });
window.audioContext = audioContext;

function setParam(instrument, path, value) {
    if (USE_PARAMMGR) instrument.node.setParamValue(path, value);
    else instrument.faustNode.setParamValue(path, value);
}

// Play one note on an instrument.
// inst: index in INSTRUMENTS
// params: per-note controls, e.g. { delay: 0.3 }
let noteCounter = 0;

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
    setParam(instrument, `${param}_freq`, freq);
    setParam(instrument, `${param}_dur`, dur_ms / 1000);
    setParam(instrument, `${param}_gain`, gain);
    for (const [k, val] of Object.entries(params))
        setParam(instrument, `${param}_${k}`, val);

    noteCounter = (noteCounter + 1) % 1024;
    setParam(instrument, `${param}_nid`, noteCounter);  // always last

};

// Set the gain of all voices to 0 and mark them as free.
// The next note sets its own gain again.
window.muteAll = () => {
    for (const [name, instrument] of Object.entries(allInstrumentNodes)) {
        instrument.busyUntil.fill(0);
        instrument.busyUntil.forEach((_, v) =>
            setParam(instrument, `/${name}/v${v}_gain`, 0));
    }
};

// Resolves when all nodes are ready.
window.dspReady = (async () => {
    const hostModule = await import(WAM_HOST_URL);
    const initializeWamHost = hostModule.initializeWamHost ?? hostModule.default;
    const [hostGroupId] = await initializeWamHost(audioContext);

    for (const { name, voices } of INSTRUMENTS) {
        const { default: Plugin } = await import(`./${name}/index.js`);
        const wam = await Plugin.createInstance(hostGroupId, audioContext);
        const node = wam.audioNode;
        if (!node) throw new Error(`WAM plugin failed to load: ${name}`);
        // ParamMgr feeds its own default values into the Faust AudioParams, which would
        // add to our direct setParamValue calls. Disconnect it (skip when using ParamMgr).
        if (!USE_PARAMMGR) node._wamNode.disconnect();
        node.connect(audioContext.destination);
        allInstrumentNodes[name] = {
            wam,
            node,                       // WAM composite node (ParamMgr access)
            faustNode: node._output,    // underlying Faust AudioWorkletNode
            busyUntil: new Array(voices).fill(0)
        };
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
    }
}

function tick() {
    try {
	const horizonMs = Math.floor((ctx.currentTime - t0) * 1000 + LOOKAHEAD_MS);
	playBatch(generateNotes(horizonMs), t0);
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
    
    // t0 = ctx.currentTime;
    // // tick();
    // tickTimer = setInterval(tick, TICK_MS);
    window.t = setInterval(() => playNote(2, 220 + Math.random() * 400, 0.2, 10000), 1000);
}

function stopLiminale() {
    clearInterval(tickTimer);
    tickTimer = null;
    muteAll();
}

function setLiminaleSeed(seed) {
    Module.ccall('eval_lisp', null, ['string'],
		 ['(' + LISP_PACKAGE + '::js-set-seed ' + seed + ')']);
}

// EOF index.js

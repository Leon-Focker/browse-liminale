// API FOR DSP CODE AND LISP
//
// Each instrument is ONE mono Faust node that contains all voices (par in the DSP).
// Poly MIDI nodes do automatic voice scheduling but don't allow per-voice parameters,
// so voices are assigned here in JS and addressed by parameter path (/<name>/v<N>_<param>).

var LISP_PACKAGE = 'liminale';
const TICK_MS = 100;
const LOOKAHEAD_MS = 500;
const START_OFFSET = 0.05;   // s, so the first notes are not already in the past

// Array that maps idx to name of the instrument and its number of voices (must match the dsp code).
const INSTRUMENTS = [
    { name: "sine", voices: 16 },
    null, // { name: "pluck", voices: 4 },
    { name: "pad", voices: 8 },
    { name: "guitar", voices: 2 },
    { name: "gong", voices: 2 },
    { name: "noise", voices: 1, bypassMaster: true },
];

const MASTER = "master"; // master.dsp
let masterNode = null;
const allInstrumentNodes = {};

const AudioCtx = window.AudioContext || window.webkitAudioContext;
const audioContext = new AudioCtx({ latencyHint: "playback" });
window.audioContext = audioContext;

// Play one note on an instrument.
// inst: index in INSTRUMENTS
// params: per-note controls, e.g. { delay: 0.3 }
// time: start in AudioContext seconds (default: now)
let noteCounter = 0;

window.playNote = (inst, freq, gain = 0.5, dur_ms = 500, params = {}, time = null) => {
    if (!INSTRUMENTS[inst]) return;
    if (gain < 0.001) return;
    const { name } = INSTRUMENTS[inst];
    const instrument = allInstrumentNodes[name];
    if (!instrument) return;

    const t = Math.max(time ?? 0, audioContext.currentTime);

    // Voice allocation on the audio clock, at scheduling time (not at sounding time):
    // take the voice that becomes free first.
    const busyUntil = instrument.busyUntil;
    const voice_nr = busyUntil.indexOf(Math.min(...busyUntil));
    busyUntil[voice_nr] = t + dur_ms / 1000;

    const node = instrument.node;
    const param = `/${name}/v${voice_nr}`;
    node.setParamValue(`${param}_freq`, freq, t);
    node.setParamValue(`${param}_dur`, dur_ms / 1000, t);
    node.setParamValue(`${param}_gain`, gain, t);
    for (const [k, val] of Object.entries(params))
        node.setParamValue(`${param}_${k}`, val, t);

    // nid packs epoch and counter: the DSP triggers on change and checks the epoch.
    noteCounter = (noteCounter + 1) % 1024;
    node.setParamValue(`${param}_nid`, instrument.epoch * 1024 + noteCounter, t);  // always last
};

// Stop everything: bump the epoch (applied immediately), so sounding notes are
// released and notes already scheduled with the old epoch are ignored by the DSP.
// All voices are marked free.
window.stopAll = () => {
    for (const [name, instrument] of Object.entries(allInstrumentNodes)) {
        instrument.busyUntil.fill(0);
        instrument.epoch = (instrument.epoch + 1) % 256;
        instrument.node.setParamValue(`/${name}/epoch`, instrument.epoch);
    }
};
window.muteAll = window.stopAll;

function setRainAmp(on) {
    const instrument = allInstrumentNodes["noise"];
    if (!instrument) return;
    instrument.node.setParamValue("/noise/v0_amp", on ? 1 : 0);
    console.log('Rain: ' + on);
}

// Creates master + instruments in the given (live or offline) context and connects them.
async function createGraph(ctx, output = ctx.destination) {
    const { createFaustNode } = await import("./create-node.js");
    const create = async (name) => {
        const { faustNode } = await createFaustNode(ctx, name, 0, false, 512, `./${name}`);
        if (!faustNode) throw new Error(`Faust DSP not compiled: ${name}`);
        return faustNode;
    };

    const master = await create(MASTER);
    master.connect(output);

    const instruments = {};
    for (const def of INSTRUMENTS) {
        if (!def) continue;
        const { name, voices, bypassMaster } = def;
        const node = await create(name);
        node.connect(bypassMaster ? output : master);
        instruments[name] = { node, busyUntil: new Array(voices).fill(0), epoch: 0 };
    }
    return { master, instruments };
}

// Resolves when all nodes are ready.
window.dspReady = (async () => {
    const { master, instruments } = await createGraph(audioContext);
    masterNode = master;
    Object.assign(allInstrumentNodes, instruments);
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
	generateNotes    = Module.cwrap('generate_notes', 'number', ['number']);
	setCursor        = Module.cwrap('set_cursor', 'number', ['number']);
	startLoop        = Module.cwrap('start_loop', 'number', []);
	setSeed          = Module.cwrap('set_seed', 'number', ['number']);
	setRestParameter = Module.cwrap('set_rest_parameter', 'number', ['number']);
	notesBuffer      = Module.cwrap('notes_buffer', 'number', []);
	resolveLisp();
    }
};

let ctx = null;
let generateNotes, setCursor, startLoop, setRestParameter, notesBuffer;

let tickTimer = null;
let t0 = 0;

function ensureAudio() {
    // For Safari, ignore the silent setting
    if (navigator.audioSession) navigator.audioSession.type = "playback";
    ctx = window.audioContext;
    if (ctx.state !== 'running') ctx.resume();
}

// Read n notes from the C buffer and schedule them on the audio clock.
// playNote() is defined above. No setTimeout: the Faust node applies the timing.
function playBatch(n, baseTime) {
    if (n === 0) return;
    const p = notesBuffer() / 8;
    const arr = Module.HEAPF64.slice(p, p + n * 6);
    for (let i = 0; i < arr.length; i += 6) {
	const t = baseTime + arr[i + 1] / 1000;
	const [inst, dur, freq, vel, del] = [arr[i], arr[i + 2], arr[i + 3], arr[i + 4], arr[i + 5]];
	playNote(inst, freq, vel / 3, dur, { delay: del }, t);
    }
}

// Repeatedly call generateNotes, collect all.
function collectNotes(totalMs, chunkMs = 100000) {
  const out = [];
  for (let h = chunkMs; h < totalMs + chunkMs; h += chunkMs) {
    const n = generateNotes(h);
    const p = notesBuffer() / 8;
    const a = Module.HEAPF64.slice(p, p + n * 6);
    for (let i = 0; i < a.length; i += 6)
      out.push({ inst: a[i], t: a[i + 1], dur: a[i + 2], freq: a[i + 3], gain: a[i + 4] / 3, params: { delay: a[i + 5] } });
  }
  return out;
}

function tick(startMS) {
    try {
        const horizonMs = Math.floor((ctx.currentTime - t0) * 1000 + LOOKAHEAD_MS) + startMS;
        playBatch(generateNotes(horizonMs), t0 - startMS / 1000);
    } catch (e) {
        console.error(e);
        stopLiminale();
    }
}

function startLiminale() {
    // already running
    if (tickTimer !== null) return;
    ensureAudio();
    startLoop();
    
    t0 = ctx.currentTime + START_OFFSET;
    // tick();
    tickTimer = setInterval(() => tick(0), TICK_MS);
}

function startLiminaleFrom(timeMS) {
    // already running
    if (tickTimer !== null) return;
    ensureAudio();
    startLoop();
   
    t0 = ctx.currentTime + START_OFFSET;
    playBatch(setCursor(timeMS), t0 - timeMS / 1000);
    tickTimer = setInterval(() => tick(timeMS), TICK_MS);
}

function renderLiminale(durSeconds, seed) {
    ensureAudio();
    setSeed(seed);
    startLoop();
    renderOffline(collectNotes(Math.round(durSeconds * 1000)), durSeconds);
}

function stopLiminale() {
    clearInterval(tickTimer);
    tickTimer = null;
    stopAll();
}

function setLiminaleSeed(seed) {
    setSeed(seed);
}

function setLiminaleRestParameter(value) {
    setRestParameter(value);
}

// duration: length in seconds before the fade out (default: last note end)
window.renderOffline = async (notes, duration, sr = 44100) => {
    const FADE = 20; // s
    const downloadButton = document.getElementById("download");
    downloadButton.textContent = 'Generating...';
    const t0 = performance.now();
    const log = (msg) => console.log(`[render +${((performance.now() - t0) / 1000).toFixed(1)}s] ${msg}`);

    duration ??= notes.reduce((m, n) => INSTRUMENTS[n.inst] ? Math.max(m, n.t + n.dur) : m, 0) / 1000;
    const length = duration + FADE;

    // drop unknown instruments and notes starting after the end of the file
    const valid = notes.filter(n => INSTRUMENTS[n.inst] && n.t < length * 1000);
    log(`${valid.length} notes (${notes.length - valid.length} skipped), ${length.toFixed(1)} s of audio`);

    const ctx = new OfflineAudioContext(2, Math.ceil(length * sr), sr);

    // common output for master and bypassing nodes
    const output = ctx.createGain();
    output.gain.setValueAtTime(1, duration);
    output.gain.linearRampToValueAtTime(0, length);
    output.connect(ctx.destination);

    const { instruments } = await createGraph(ctx, output);
    log("instruments loaded");

    // same voice allocation as playNote (voice that becomes free first)
    let nid = 0;
    for (const n of valid.sort((a, b) => a.t - b.t)) {
        const { name } = INSTRUMENTS[n.inst];
        const { node, busyUntil } = instruments[name];
        const v = busyUntil.indexOf(Math.min(...busyUntil));
        busyUntil[v] = n.t + n.dur;

        const t = Math.max(128 / sr, n.t / 1000);   // not at 0, so the first block is settled
        const p = `/${name}/v${v}`;
        const set = (k, val) => node.parameters.get(`${p}_${k}`)?.setValueAtTime(val, t);
        set("freq", n.freq);
        set("dur", n.dur / 1000);
        set("gain", n.gain ?? 0.5);
        for (const [k, val] of Object.entries(n.params ?? {})) set(k, val);
        set("nid", (++nid) % 1024);                  // trigger last
    }

    log("parameters scheduled, rendering...");
    let timer;
    if (length > 5 && typeof ctx.suspend === "function") {   // progress every 10%
        for (let k = 1; k < 10; k++)
            ctx.suspend(length * k / 10).then(() => { log(`${k * 10}%`); ctx.resume(); });
    } else {                                     // e.g. Firefox has no OfflineAudioContext.suspend
        timer = setInterval(() => log("still rendering..."), 10000);
    }
    const rendered = await ctx.startRendering();
    clearInterval(timer);
    log("rendering done, encoding WAV...");
    const blob = toWav(rendered);
    log(`done: ${(blob.size / 1e6).toFixed(1)} MB`);
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = "liminale.wav";
    a.click();

    downloadButton.textContent = 'Download';
    return blob;
};

// 16-bit PCM WAV (samples are clipped to [-1, 1])
function toWav(buf) {
    const ch = buf.numberOfChannels, n = buf.length;
    const d = new DataView(new ArrayBuffer(44 + n * ch * 2));
    const s = (o, t) => [...t].forEach((c, i) => d.setUint8(o + i, c.charCodeAt(0)));
    s(0, "RIFF"); d.setUint32(4, 36 + n * ch * 2, true); s(8, "WAVEfmt ");
    d.setUint32(16, 16, true); d.setUint16(20, 1, true); d.setUint16(22, ch, true);
    d.setUint32(24, buf.sampleRate, true); d.setUint32(28, buf.sampleRate * ch * 2, true);
    d.setUint16(32, ch * 2, true); d.setUint16(34, 16, true);
    s(36, "data"); d.setUint32(40, n * ch * 2, true);
    for (let c = 0; c < ch; c++) {
        const data = buf.getChannelData(c);
        for (let i = 0; i < n; i++) {
            const x = Math.max(-1, Math.min(1, data[i]));
            d.setInt16(44 + (i * ch + c) * 2, x < 0 ? x * 0x8000 : x * 0x7fff, true);
        }
    }
    return new Blob([d], { type: "audio/wav" });
}

// EOF index.js

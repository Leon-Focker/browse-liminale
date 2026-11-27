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
    { name: "noise",  voices: 1 },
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
    if (gain < 0.01) return;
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

// Resolves when all nodes are ready.
window.dspReady = (async () => {
    const { createFaustNode } = await import("./create-node.js");
    
    // first the master
    const { faustNode: master } = await createFaustNode(audioContext, MASTER, 0, false, 512, `./${MASTER}`);
    if (!master) throw new Error(`Faust DSP not compiled: ${MASTER}`);
    master.connect(audioContext.destination);
    masterNode = master;
    
    for (const def of INSTRUMENTS) {
        if (!def) continue;
        const { name, voices } = def;
        const { faustNode } = await createFaustNode(audioContext, name, 0, false, 512, `./${name}`);
        if (!faustNode) throw new Error(`Faust DSP not compiled: ${name}`);
        faustNode.connect(masterNode);   // connect to master
        allInstrumentNodes[name] = { node: faustNode, busyUntil: new Array(voices).fill(0), epoch: 0 };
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
	generateNotes = Module.cwrap('generate_notes', 'number', ['number']);
	setCursor = Module.cwrap('set_cursor', 'number', ['number']);
	notesBuffer   = Module.cwrap('notes_buffer', 'number', []);
	resolveLisp();
    }
};

let ctx = null;
let generateNotes, setCursor, notesBuffer;

let tickTimer = null;
let t0 = 0;

function ensureAudio() {
    ctx = window.audioContext;
    if (ctx.state === 'suspended') ctx.resume();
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

    Module.ccall('eval_lisp', null, ['string'],
                 ['(' + LISP_PACKAGE + '::js-start-loop-no-pluck)']);
    
    t0 = ctx.currentTime + START_OFFSET;
    // tick();
    tickTimer = setInterval(() => tick(0), TICK_MS);
}

function startLiminaleFrom(timeMS) {
    // already running
    if (tickTimer !== null) return;
    ensureAudio();

    Module.ccall('eval_lisp', null, ['string'],
                 ['(' + LISP_PACKAGE + '::js-start-loop)']);
   
    t0 = ctx.currentTime + START_OFFSET;
    playBatch(setCursor(timeMS), t0 - timeMS / 1000);
    tickTimer = setInterval(() => tick(timeMS), TICK_MS);
}

function renderLiminale(durSeconds, seed) {
    ensureAudio();
    Module.ccall('eval_lisp', null, ['string'],
		 ['(' + LISP_PACKAGE + '::js-set-seed ' + seed + ')']);
    Module.ccall('eval_lisp', null, ['string'],
                 ['(' + LISP_PACKAGE + '::js-start-loop)']);
    renderOffline(collectNotes(Math.round(durSeconds * 1000), 100000));
}

function stopLiminale() {
    clearInterval(tickTimer);
    tickTimer = null;
    stopAll();
}

function setLiminaleSeed(seed) {
    Module.ccall('eval_lisp', null, ['string'],
		 ['(' + LISP_PACKAGE + '::js-set-seed ' + seed + ')']);
}


// // Offline rendering of ALL instruments into one WAV file (browser).
// Same note format as playNote / the Lisp buffer (times in ms):
//   renderOffline([{ t: 0, inst: 0, freq: 440, gain: 0.3, dur: 500, params: { delay: 0.3 } }, ...])
// Optional 2nd argument: total length in seconds (default: last note end + 1 s).

window.renderOffline = async (notes, seconds, sr = 44100) => {
    document.getElementById("display-render").innerHTML = "<p>Generating a soundfile...</p>";
    const t0 = performance.now();
    const log = (msg) => console.log(`[render +${((performance.now() - t0) / 1000).toFixed(1)}s] ${msg}`);
    // drop notes whose instrument index is not in INSTRUMENTS
    const valid = notes.filter(n => INSTRUMENTS[n.inst]);
    if (valid.length < notes.length)
        log(`skipping ${notes.length - valid.length} notes with unknown instrument`);
    notes = valid;
    const end = notes.reduce((m, n) => Math.max(m, n.t + n.dur), 0) / 1000;
    const length = seconds ?? end + 1;
    const ctx = new OfflineAudioContext(2, Math.ceil(length * sr), sr);
    log(`${notes.length} notes, ${length.toFixed(1)} s of audio`);
    const { createFaustNode } = await import("./create-node.js");

    // first the master
    const { faustNode: master } = await createFaustNode(ctx, MASTER, 0, false, 512, `./${MASTER}`);
    if (!master) throw new Error(`Faust DSP not compiled: ${MASTER}`);
    master.connect(ctx.destination);
    masterNode = master;
 
    // one plain Faust node per instrument (no WAM), all summed into the destination
    const inst = {};
    for (const def of INSTRUMENTS) {
        if (!def) continue;
        const { name, voices } = def;
	
        const { faustNode } = await createFaustNode(ctx, name, 0, false, 512, `./${name}`);
        if (!faustNode) throw new Error(`Faust DSP not compiled: ${name}`);
        faustNode.connect(masterNode);   // connect to master
        inst[name] = { params: faustNode.parameters, busyUntil: new Array(voices).fill(0) };
    }
    

    log("instruments loaded");
 
    // Schedule parameters on the AudioParams at exact times, with the same
    // voice allocation as playNote (voice that becomes free first).
    let nid = 0;
    for (const n of [...notes].sort((a, b) => a.t - b.t)) {
        const def = INSTRUMENTS[n.inst];
        if (!def) continue;
        const { name } = def;
        const { params, busyUntil } = inst[name];
        const v = busyUntil.indexOf(Math.min(...busyUntil));
        busyUntil[v] = n.t + n.dur;
 
        const t = Math.max(128 / sr, n.t / 1000);   // not at 0, so the first block is settled
        const p = `/${name}/v${v}`;
        const set = (k, val) => params.get(`${p}_${k}`)?.setValueAtTime(val, t);
        set("freq", n.freq);
        set("dur", n.dur / 1000);
        set("gain", n.gain ?? 0.5);
        for (const [k, val] of Object.entries(n.params ?? {})) set(k, val);
        set("nid", (++nid) % 1024);                  // trigger last
    }
 
    log("parameters scheduled, rendering...");
    let timer;
    if (length > 5 && typeof ctx.suspend === "function") {   // progress every 10% of the audio length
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
    
    document.getElementById("display-render").innerHTML = "";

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

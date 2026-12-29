.pragma library
// The equalizer, mono and balance: everything between the apps and the speaker, as numbers and as a PipeWire filter
const BANDS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
const MOST = 12;            // dB, up or down
const BASS = 7;             // what the bass button adds, under about 110 Hz
const PRESETS = {
    flat: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], bass: [5, 5, 4, 2, 0, 0, 0, 0, 0, 0], voice: [-4, -3, -1, 1, 3, 4, 4, 2, 0, -1],
    bright: [0, 0, 0, 0, 0, 1, 2, 4, 5, 5], soft: [2, 2, 1, 0, -1, -2, -2, -3, -4, -4], night: [-6, -5, -3, 0, 1, 2, 2, 1, -1, -2]
};
function hz(n) { return n < 1000 ? String(n) : n / 1000 + "k" }
function bands(l) { return Array.isArray(l) && l.length === BANDS.length && l.every(n => typeof n === "number" && isFinite(n)) ? l.map(n => Math.max(-MOST, Math.min(MOST, Math.round(n * 2) / 2))) : PRESETS.flat }
// Every number in the filter: { name: value }. Louder bands first make everything quieter, or loud songs would crackle.
function values(gains, bass, mono, balance) {
    const g = bands(gains), top = Math.max(0, ...g.map((n, i) => n + (bass && i < 3 ? BASS : 0))), pre = Math.pow(10, -top / 20);
    const left = pre * Math.min(1, 1 - balance / 100), right = pre * Math.min(1, 1 + balance / 100), out = {};
    const n = v => Math.round(v * 10000) / 10000;
    out["mL:Gain 1"] = n(mono ? left / 2 : left); out["mL:Gain 2"] = n(mono ? left / 2 : 0);
    out["mR:Gain 1"] = n(mono ? right / 2 : 0); out["mR:Gain 2"] = n(mono ? right / 2 : right);
    for (const s of ["L", "R"]) { out["b" + s + ":Gain"] = bass ? BASS : 0; g.forEach((v, i) => out["e" + s + i + ":Gain"] = v) }
    return out;
}
function dot(n) { return Number.isInteger(n) ? n + ".0" : String(n) }
function props(v) { return "{ params = [ " + Object.keys(v).map(k => `"${k}" ${dot(v[k])}`).join(" ") + " ] }" }
// The filter as a program of its own (`pipewire -c`). It's a "smart" filter: WirePlumber puts it in front of whatever
// speaker is picked, the speaker stays the one that's picked, and when the program ends the sound goes straight there again.
function conf(v) {
    const node = (name, label, more) => { const c = Object.keys(v).filter(k => k.startsWith(name + ":")).map(k => `"${k.split(":")[1]}" = ${dot(v[k])}`).concat(more || []); return `{ type = builtin name = ${name} label = ${label}` + (c.length ? ` control = { ${c.join(" ")} }` : "") + " }" };
    const nodes = [], links = [], link = (a, b) => links.push(`{ output = "${a}" input = "${b}" }`);
    for (const s of ["L", "R"]) {
        nodes.push(node("i" + s, "copy"), node("m" + s, "mixer"), node("b" + s, "bq_lowshelf", ['"Freq" = 110.0', '"Q" = 0.7']));
        link("iL:Out", `m${s}:In 1`); link("iR:Out", `m${s}:In 2`); link(`m${s}:Out`, `b${s}:In`);
        BANDS.forEach((f, i) => { nodes.push(node("e" + s + i, "bq_peaking", [`"Freq" = ${dot(f)}`, '"Q" = 1.41'])); link(i ? `e${s}${i - 1}:Out` : `b${s}:Out`, `e${s}${i}:In`) });
    }
    return `# written by Lumen: the equalizer, mono and balance
context.properties = { log.level = 1 }
context.spa-libs = { audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }
context.modules = [
  { name = libpipewire-module-rt flags = [ ifexists nofail ] }
  { name = libpipewire-module-protocol-native }
  { name = libpipewire-module-client-node }
  { name = libpipewire-module-adapter }
  { name = libpipewire-module-filter-chain args = {
      node.description = "Lumen sound" media.name = "Lumen sound"
      filter.graph = {
        nodes = [ ${nodes.join("\n          ")} ]
        links = [ ${links.join("\n          ")} ]
        inputs = [ "iL:In" "iR:In" ] outputs = [ "eL9:Out" "eR9:Out" ]
      }
      audio.channels = 2 audio.position = [ FL FR ]
      capture.props = { node.name = lumen-sound media.class = Audio/Sink filter.smart = true filter.smart.name = lumen-sound priority.session = 1 }
      playback.props = { node.name = lumen-sound-out node.passive = true }
  } }
]
`;
}

.pragma library
// The pets, drawn in letters: one letter is one pixel, and each pet has its own colour for it. They look to the right.
const CAT_TOP = [
    "...............k....k.",
    "..............kpk..kpk",
    "..............kopkkopk",
    ".kk...........kooooook",
    "kosk..........koeooeok",
    "kok...........kowwnwwk"];
const CAT_BODY = [
    "kookkkkkkkkkkkkowwwwk.",
    ".kooossosssossookkkk..",
    "..kooosoossoosoook....",
    "..koooooooooooooook...",
    "..kooooowwwwwoooook..."];
const LEGS = [
    ["..kokkokkkkkkokkok....", "..kok.kok...kok.kok...", "..kkk.kkk...kkk.kkk..."],
    ["..kokokkkkkkkkokok....", ".kok..kok...kok.kok...", ".kkk..kkk..kkk...kkk.."],
    ["..kokkokkkkkkokkok....", "...kokkok....kokkok...", "...kkkkkk....kkkkkk..."],
    ["..kookokkkkkkokokk....", "..kok..kok.kok..kok...", ".kkk...kkk.kkk..kkk..."]];
const SIT = [
    "......k....k..........",
    ".....kpk..kpk.........",
    ".....kopkkopk.........",
    ".....kooooook.........",
    ".....koeooeok.........",
    ".....kowwnwwk.........",
    "......kowwwk..........",
    ".....koowwook.........",
    "....koowwwwook........",
    "....koowwwwoook.......",
    "...kooowwwwoosok......",
    "...koookwwkooosk..kk..",
    "...koookwwkoooskkkook.",
    "...kwwkkwwkwwkoooooook",
    "....kk..kk.kkkkkkkkkk."];
const SLEEP = [
    "", "", "", "", "", "",
    "..k....k...kkkkk......",
    ".kpk..kpkkkooosok.....",
    ".kopkkopkoosooosok....",
    ".kooooookososooosok...",
    ".kocoocokoosoosoook...",
    ".kowwnwwkoooosooook...",
    "..kowwwwkoooooooook...",
    "...kkkkkooooookkkkkk..",
    "......kkkkkkkkooooosk."];
const FOX_TOP = [
    "...............k....k.",
    "..............kdk..kdk",
    "..............kodkkodk",
    "..............kooooook",
    ".kkkk.........koeooeok",
    "kwwook........kwwoowwk"];
const FOX_BODY = [
    "kwwoookkkkkkkkkowwwwnk",
    ".kwoooooooooooookwwkk.",
    "..kkooooooooooooowk...",
    "...koooooooooooowwk...",
    "...kooooooooooowwwk..."];
const FOX_LEGS = [
    ["...kookkkkkkkkokkok...", "...kdk.kdk..kdk.kdk...", "...kkk.kkk..kkk.kkk..."],
    ["...kookkkkkkkkokok....", "..kdk..kdk..kdk.kdk...", "..kkk..kkk.kkk...kkk.."],
    ["...kookkkkkkkkokkok...", "....kdkkdk...kdkkdk...", "....kkkkkk...kkkkkk..."],
    ["...kookkkkkkkkokkok...", "...kdk..kdkkdk..kdk...", "..kkk...kkkkkk..kkk..."]];
const FOX_SIT = [
    "......k....k..........",
    ".....kdk..kdk.........",
    ".....kodkkodk.........",
    ".....kooooook.........",
    ".....koeooeok....kkk..",
    ".....kwwoowwk...kwwwk.",
    "......kwnnwk...kwwwwwk",
    ".....kowwwwok..kwwoook",
    ".....koowwook.koooooow",
    "....kooowwoook.koooook",
    "....koookwkoook.kooook",
    "....koookwkoookkoooook",
    "....kddkkwkddkkoooook.",
    "....kddkkwkddkooookk..",
    ".....kk..k.kkkkkkk...."];
const FOX_SLEEP = [
    "", "", "", "", "", "",
    "..k....k....kkkkk.....",
    ".kdk..kdkkkkooooookk..",
    ".kodkkodkooooooooooook",
    ".kooooookooooooooooook",
    ".kocoocokooooooooooook",
    ".kwwoowwkooooooooooook",
    "..kwnnwwkkkkkkkooooook",
    "...kkkkwwwwwoooooooook",
    "......kkkkkkkkkkkkkkk."];
const DUCK_TOP = [
    "",
    "............kkkkk.....",
    "...........kyyyyyk....",
    "...........kyyyyyyk...",
    "...........kyyeyyykkk.",
    "...........kyyyyyknnnk"];
const DUCK_BODY = [
    ".kk........kyyyyyknkk.",
    "kyyk....kkkkyyyyyk....",
    "kyyykkkkyyyyyyyyyk....",
    ".kyyyyyysssssyyyyk....",
    "..kyyyyyssssyyyyyk....",
    "...kyyyyysssyyyyk....."];
const DUCK_LEGS = [
    ["....kkyyyyyyykkk......", ".......nk..nk.........", ".......nnk.nnk........"],
    ["....kkyyyyyyykkk......", "......nk....nk........", ".....nnk....nnk......."],
    ["....kkyyyyyyykkk......", "........nknk..........", "........nnnnk........."],
    ["....kkyyyyyyykkk......", ".......nk..nk.........", "......nnk...nnk......."]];
const DUCK_SIT = [
    "", "", "", "",
    "............kkkkk.....",
    "...........kyyyyyk....",
    "...........kyyyyyyk...",
    "...........kyyeyyykkk.",
    "...........kyyyyyknnnk",
    ".kk........kyyyyyknkk.",
    "kyyk....kkkkyyyyyk....",
    "kyyykkkkyyyyyyyyyk....",
    ".kyyyyyysssssyyyyk....",
    "..kyyyyyssssyyyyk.....",
    "...kkkkkkkkkkkkk......"];
const DUCK_SLEEP = [
    "", "", "", "", "", "", "",
    "......kkkkk...........",
    ".....kyyyyyk..........",
    ".kk..kyycyyykkkkk.....",
    "kyyk.knnyyyyyyyyyk....",
    "kyyykkknyyyyyyyyyyk...",
    ".kyyyyyysssssyyyyyk...",
    "..kyyyyyssssyyyyyk....",
    "...kkkkkkkkkkkkkk....."];
const PETS = {
    cat: { walk: LEGS.map(l => CAT_TOP.concat(CAT_BODY, l)), sit: SIT, sleep: SLEEP, ink: { k: "#3a2418", o: "#f0a049", s: "#c9702a", p: "#f7b7a3", w: "#fff3e0", n: "#d9697a", e: "#26361f", c: "#3a2418" }, hat: { walk: [14, 2], sit: [5, 2], sleep: [1, 8] } },
    fox: { walk: FOX_LEGS.map(l => FOX_TOP.concat(FOX_BODY, l)), sit: FOX_SIT, sleep: FOX_SLEEP, ink: { k: "#3b1a12", o: "#e2632b", s: "#b9471c", d: "#4a231a", w: "#fff1e2", n: "#231412", e: "#231412", c: "#3b1a12" }, hat: { walk: [14, 2], sit: [5, 2], sleep: [1, 8] } },
    duck: { walk: DUCK_LEGS.map(l => DUCK_TOP.concat(DUCK_BODY.slice(0, 6), l)), sit: DUCK_SIT, sleep: DUCK_SLEEP, ink: { k: "#5a4312", y: "#ffd84d", s: "#eab52c", n: "#f08a2c", e: "#2a2312", c: "#5a4312" }, hat: { walk: [10, 2], sit: [10, 5], sleep: [4, 8] } } };
// what's on its head at this time of year, eight wide
const HATS = {
    winter: ["...ww...", "..bbbb..", ".bbbbbb.", ".vwvwvw."],
    halloween: ["....u...", "...uu...", "..uuuu..", ".uggggu.", "uuuuuuuu"],
    party: ["...g....", "...rr...", "..bbbr..", ".rrrbbb."] };
const HAT_INK = { w: "#f4f6fa", r: "#e0525c", u: "#4a3a72", g: "#f3a53a", b: "#3f7fc4", v: "#2c5f9a" };
const HEART = [".r.r.", "rrrrr", ".rrr.", "..r.."], ZED = ["www", "..w", ".w.", "www"];
function hat(date) { const m = date.getMonth() + 1, d = date.getDate(); return (m === 12 && d === 31) || (m === 1 && d === 1) ? "party" : m === 12 || m <= 2 ? "winter" : m === 10 && d >= 18 ? "halloween" : "" }

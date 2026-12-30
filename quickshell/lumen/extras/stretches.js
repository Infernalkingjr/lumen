.pragma library
// Stretches at a desk, each as two poses it goes back and forth between. A pose is joints in a box of 100 by 120:
// head, neck, hips, elbow and hand left and right, knee and foot left and right
const STAND = { head: [50, 18], neck: [50, 32], hip: [50, 68], el: [38, 46], hl: [35, 62], er: [62, 46], hr: [65, 62], kl: [45, 90], fl: [44, 112], kr: [55, 90], fr: [56, 112] };
function pose(o) { return Object.assign({}, STAND, o) }
const LIST = [
    { name: "Reach up", about: "Both hands high, and make yourself long", a: pose({ el: [40, 22], hl: [44, 6], er: [60, 22], hr: [56, 6] }), b: pose({ head: [50, 15], neck: [50, 29], el: [41, 17], hl: [46, 0], er: [59, 17], hr: [54, 0] }) },
    { name: "Ear to shoulder", about: "Let your head hang to one side, then the other", a: pose({ head: [42, 21] }), b: pose({ head: [58, 21] }) },
    { name: "Lean to the side", about: "One arm over your head, and lean away from it", a: pose({ head: [38, 22], neck: [42, 34], el: [30, 48], hl: [32, 64], er: [48, 18], hr: [32, 8] }), b: pose({ head: [62, 22], neck: [58, 34], el: [52, 18], hl: [68, 8], er: [70, 48], hr: [68, 64] }) },
    { name: "Shoulders up and down", about: "Pull them to your ears, then let them drop", a: pose({ neck: [50, 33], head: [50, 21], el: [36, 42], hl: [34, 57], er: [64, 42], hr: [66, 57] }), b: pose({ el: [39, 50], hl: [36, 67], er: [61, 50], hr: [64, 67] }) },
    { name: "Open your chest", about: "Arms out wide and back, look up a little", a: pose({ el: [34, 36], hl: [20, 34], er: [66, 36], hr: [80, 34] }), b: pose({ head: [50, 17], el: [33, 33], hl: [16, 26], er: [67, 33], hr: [84, 26] }) },
    { name: "Hang down", about: "Bend forward slowly and let your arms hang", a: pose({ head: [30, 60], neck: [38, 52], hip: [58, 62], el: [36, 68], hl: [35, 84], er: [40, 69], hr: [40, 86], kl: [56, 88], kr: [60, 88], fl: [55, 112], fr: [62, 112] }), b: pose({ head: [30, 68], neck: [37, 58], hip: [58, 62], el: [36, 76], hl: [36, 93], er: [40, 77], hr: [41, 95], kl: [56, 88], kr: [60, 88], fl: [55, 112], fr: [62, 112] }) },
    { name: "Up on your toes", about: "Slowly up, and slowly down again", a: pose({}), b: pose({ head: [50, 10], neck: [50, 24], hip: [50, 60], el: [38, 38], hl: [35, 54], er: [62, 38], hr: [65, 54], kl: [46, 83], fl: [44, 104], kr: [54, 83], fr: [56, 104] }) }
];
function between(p, q, f) { const o = {}; for (const k in p) o[k] = [p[k][0] + (q[k][0] - p[k][0]) * f, p[k][1] + (q[k][1] - p[k][1]) * f]; return o }

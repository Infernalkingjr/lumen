.pragma library
// The formula sheet, and the unit circle. Each: [what it is, how it goes, what the letters are]
const SHEET = [
    { name: "Algebra", list: [
        ["Quadratic formula", "x = (−b ± √(b² − 4ac)) / 2a", "for ax² + bx + c = 0"], ["Square of a sum", "(a + b)² = a² + 2ab + b²", ""], ["Square of a difference", "(a − b)² = a² − 2ab + b²", ""], ["Difference of squares", "a² − b² = (a + b)(a − b)", ""],
        ["Sum of cubes", "a³ + b³ = (a + b)(a² − ab + b²)", ""], ["Difference of cubes", "a³ − b³ = (a − b)(a² + ab + b²)", ""], ["Completing the square", "x² + bx = (x + b/2)² − (b/2)²", ""] ] },
    { name: "Powers and logs", list: [
        ["Multiply", "aᵐ · aⁿ = aᵐ⁺ⁿ", ""], ["Divide", "aᵐ / aⁿ = aᵐ⁻ⁿ", "a isn't 0"], ["Power of a power", "(aᵐ)ⁿ = aᵐⁿ", ""], ["Negative power", "a⁻ⁿ = 1 / aⁿ", "a isn't 0"], ["Fraction as a power", "a^(1/n) = ⁿ√a", "a is 0 or more"],
        ["What a log is", "log_b(x) = y  means  bʸ = x", "b above 0 and not 1, x above 0"], ["Log of a product", "log(xy) = log x + log y", ""], ["Log of a fraction", "log(x/y) = log x − log y", ""], ["Log of a power", "log(xⁿ) = n · log x", ""], ["Change the base", "log_b(x) = log x / log b", ""] ] },
    { name: "Lines", list: [
        ["Slope", "m = (y₂ − y₁) / (x₂ − x₁)", ""], ["Slope and intercept", "y = mx + b", "b is where it crosses the y axis"], ["Point and slope", "y − y₁ = m(x − x₁)", ""], ["Distance", "d = √((x₂ − x₁)² + (y₂ − y₁)²)", ""], ["Middle of two points", "((x₁ + x₂)/2, (y₁ + y₂)/2)", ""], ["At a right angle", "m₁ · m₂ = −1", "neither is flat"] ] },
    { name: "Areas", list: [
        ["Triangle", "A = ½ · b · h", ""], ["Triangle from its sides", "A = √(s(s − a)(s − b)(s − c))", "s = (a + b + c)/2"], ["Parallelogram", "A = b · h", ""], ["Trapezoid", "A = ½ · (a + b) · h", "a and b are the parallel sides"], ["Circle", "A = πr²", ""], ["Around a circle", "C = 2πr", ""], ["Part of a circle", "A = (θ/360) · πr²", "θ in degrees"] ] },
    { name: "Solids", list: [
        ["Box", "V = l · w · h", ""], ["Cylinder", "V = πr²h", "surface 2πr² + 2πrh"], ["Cone", "V = ⅓ · πr²h", "surface πr² + πr√(r² + h²)"], ["Pyramid", "V = ⅓ · base · h", ""], ["Ball", "V = ⁴⁄₃ · πr³", "surface 4πr²"] ] },
    { name: "Trigonometry", list: [
        ["Pythagoras", "a² + b² = c²", "c is the longest side, right angle only"], ["Sine", "sin θ = opposite / hypotenuse", ""], ["Cosine", "cos θ = adjacent / hypotenuse", ""], ["Tangent", "tan θ = opposite / adjacent = sin θ / cos θ", ""], ["The one to know", "sin²θ + cos²θ = 1", ""],
        ["Law of sines", "a / sin A = b / sin B = c / sin C", ""], ["Law of cosines", "c² = a² + b² − 2ab · cos C", ""], ["Area with an angle", "A = ½ · ab · sin C", ""],
        ["Sine of a sum", "sin(a + b) = sin a cos b + cos a sin b", ""], ["Cosine of a sum", "cos(a + b) = cos a cos b − sin a sin b", ""], ["Double sine", "sin 2θ = 2 sin θ cos θ", ""], ["Double cosine", "cos 2θ = cos²θ − sin²θ", ""], ["Degrees to radians", "rad = deg · π / 180", ""] ] },
    { name: "Rows of numbers", list: [
        ["Arithmetic, the nth", "aₙ = a₁ + (n − 1)d", "d is the step"], ["Arithmetic, added up", "S = n(a₁ + aₙ) / 2", ""], ["Geometric, the nth", "aₙ = a₁ · rⁿ⁻¹", "r is what it's multiplied by"], ["Geometric, added up", "S = a₁(1 − rⁿ) / (1 − r)", "r isn't 1"], ["Geometric, without end", "S = a₁ / (1 − r)", "r between −1 and 1"] ] },
    { name: "Chance and data", list: [
        ["Mean", "x̄ = (x₁ + … + xₙ) / n", ""], ["Standard deviation", "σ = √(Σ(x − x̄)² / n)", "for a sample, n − 1"], ["In order", "nPr = n! / (n − r)!", ""], ["In any order", "nCr = n! / (r! (n − r)!)", ""], ["A or B", "P(A or B) = P(A) + P(B) − P(A and B)", ""], ["A and B", "P(A and B) = P(A) · P(B)", "when they don't affect each other"], ["A when B happened", "P(A | B) = P(A and B) / P(B)", ""] ] },
    { name: "Calculus", list: [
        ["What it is", "f′(x) = lim h→0 (f(x + h) − f(x)) / h", ""], ["Power", "(xⁿ)′ = n · xⁿ⁻¹", ""], ["Product", "(fg)′ = f′g + fg′", ""], ["Fraction", "(f/g)′ = (f′g − fg′) / g²", ""], ["One in another", "f(g(x))′ = f′(g(x)) · g′(x)", ""], ["Sine and cosine", "(sin x)′ = cos x,  (cos x)′ = −sin x", ""], ["e and ln", "(eˣ)′ = eˣ,  (ln x)′ = 1/x", ""], ["Integral of a power", "∫xⁿ dx = xⁿ⁺¹/(n + 1) + C", "n isn't −1"], ["From a to b", "∫ f(x) dx = F(b) − F(a)", ""] ] },
    { name: "Physics", list: [
        ["Speed", "v = d / t", ""], ["Speeding up", "v = v₀ + at", ""], ["How far", "d = v₀t + ½at²", ""], ["Without time", "v² = v₀² + 2ad", ""], ["Force", "F = ma", "newtons"], ["Weight", "W = mg", "g = 9.8 m/s² on Earth"], ["Moving energy", "E = ½mv²", "joules"], ["Height energy", "E = mgh", ""], ["Momentum", "p = mv", ""], ["Work", "W = F · d", "along the force"], ["Power", "P = W / t", "watts"], ["Gravity", "F = G · m₁m₂ / r²", "G = 6.674 × 10⁻¹¹"],
        ["Ohm's law", "V = IR", ""], ["Electric power", "P = VI", ""], ["Waves", "v = fλ", ""], ["Pressure", "p = F / A", "pascals"] ] },
    { name: "Chemistry", list: [
        ["Density", "ρ = m / V", ""], ["Moles", "n = m / M", "M is the molar mass"], ["Particles", "N = n · 6.022 × 10²³", ""], ["Concentration", "c = n / V", "moles in a litre"], ["Thinning it", "c₁V₁ = c₂V₂", ""], ["Ideal gas", "PV = nRT", "R = 8.314 J/(mol·K), T in kelvin"], ["Heat", "q = mcΔT", ""], ["pH", "pH = −log[H⁺]", ""], ["Kelvin", "K = °C + 273.15", ""] ] }
];
function find(q) { const w = q.trim().toLowerCase().split(/\s+/).filter(x => x); return !w.length ? SHEET : SHEET.map(g => ({ name: g.name, list: g.list.filter(f => w.every(x => (g.name + " " + f[0] + " " + f[1]).toLowerCase().includes(x))) })).filter(g => g.list.length) }
// the sixteen angles with exact values: degrees, radians, cos, sin, tan
const H = "1/2", T = "√2/2", R = "√3/2", M = s => s === "0" ? "0" : "−" + s;
const CIRCLE = [[0, "0", "1", "0", "0"], [30, "π/6", R, H, "√3/3"], [45, "π/4", T, T, "1"], [60, "π/3", H, R, "√3"], [90, "π/2", "0", "1", ""], [120, "2π/3", M(H), R, M("√3")], [135, "3π/4", M(T), T, "−1"], [150, "5π/6", M(R), H, M("√3/3")],
    [180, "π", "−1", "0", "0"], [210, "7π/6", M(R), M(H), "√3/3"], [225, "5π/4", M(T), M(T), "1"], [240, "4π/3", M(H), M(R), "√3"], [270, "3π/2", "0", "−1", ""], [300, "5π/3", H, M(R), M("√3")], [315, "7π/4", T, M(T), "−1"], [330, "11π/6", R, M(H), M("√3/3")]
].map(a => ({ deg: a[0], rad: a[1], cos: a[2], sin: a[3], tan: a[4] || "there is none" }));

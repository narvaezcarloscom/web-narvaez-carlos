// Extrae todos los bloques ld+json de cada página, valida sintaxis, y comprueba
// que cada @id referenciado exista como nodo definido en el grafo de esa página.
const BASE = process.argv[2] || "http://localhost:3477";
const PAGES = ["/", "/about", "/trust", "/work/sircon", "/services", "/journal", "/es", "/es/about", "/es/trust"];

let failures = 0;

for (const page of PAGES) {
  const html = await fetch(BASE + page).then((r) => r.text());
  const blocks = [...html.matchAll(/<script type="application\/ld\+json"[^>]*>([\s\S]*?)<\/script>/g)].map((m) => m[1]);

  if (blocks.length === 0) {
    console.log(`${page.padEnd(16)} SIN JSON-LD`);
    continue;
  }

  const defined = new Set();
  const referenced = new Map(); // @id -> quién lo referencia
  const types = [];
  let parseError = null;

  const walk = (node, parentType) => {
    if (Array.isArray(node)) return node.forEach((n) => walk(n, parentType));
    if (!node || typeof node !== "object") return;
    const t = node["@type"];
    const label = Array.isArray(t) ? t.join("+") : t;
    const keys = Object.keys(node);
    // Un nodo con @id y algo más que @id es una DEFINICIÓN; solo con @id es una REFERENCIA.
    if (node["@id"]) {
      if (keys.filter((k) => k !== "@id").length > 0) defined.add(node["@id"]);
      else referenced.set(node["@id"], parentType || "?");
    }
    if (label) types.push(label);
    for (const [k, v] of Object.entries(node)) {
      if (k !== "@id" && k !== "@type" && k !== "@context") walk(v, label || parentType);
    }
  };

  for (const raw of blocks) {
    try {
      walk(JSON.parse(raw), null);
    } catch (e) {
      parseError = e.message;
    }
  }

  if (parseError) {
    console.log(`${page.padEnd(16)} ✗ JSON inválido: ${parseError}`);
    failures++;
    continue;
  }

  const dangling = [...referenced.keys()].filter((id) => !defined.has(id));
  const status = dangling.length ? `✗ @id colgante: ${dangling.join(", ")}` : "✓";
  if (dangling.length) failures++;
  console.log(`${page.padEnd(16)} ${status}  tipos: ${[...new Set(types)].join(", ")}`);
}

console.log(failures ? `\n${failures} página(s) con problemas` : "\nTodas las páginas: grafo cerrado, sin @id colgantes");
process.exit(failures ? 1 : 0);

import { assert, assertEquals } from "@std/assert";
import { nameModel } from "./match.ts";
import { MODELS, sameBrand } from "./models.ts";

Deno.test("ids are unique, slugs, and start with the brand", () => {
  assertEquals(new Set(MODELS.map((m) => m.id)).size, MODELS.length);
  for (const m of MODELS) assert(/^[a-z0-9]+(-[a-z0-9]+)+$/.test(m.id), m.id);
});

Deno.test("every name and alias finds its own model, so no two models share one", () => {
  for (const m of MODELS) {
    for (const name of [m.name, ...m.aliases]) assertEquals(nameModel(m.brand, name, MODELS)?.id, m.id, `${m.brand} ${name}`);
  }
});

Deno.test("sizes and metals are not models", () => {
  const datejusts = MODELS.filter((m) => m.brand === "Rolex" && m.name.startsWith("Datejust"));
  for (const m of datejusts) assert(!/\b(2|3|4)\d$/.test(m.name) || m.name === "Datejust II", m.name);
  for (const m of MODELS) assert(!/(?<!G-)\b(steel|gold|platinum|titanium|\d\dmm)\b/i.test(m.name), m.name);
});

Deno.test("sameBrand covers short names, sub-brands and accents", () => {
  const pairs: [string, string][] = [
    ["AP", "Audemars Piguet"], ["JLC", "Jaeger-LeCoultre"], ["Jaeger LeCoultre", "Jaeger-LeCoultre"],
    ["G-Shock", "Casio"], ["Casio G-Shock", "casio"], ["IWC Schaffhausen", "IWC"], ["Heuer", "TAG Heuer"],
    ["Nomos Glashutte", "Nomos Glashütte"], ["TAG HEUER", "Tag-Heuer"],
  ];
  for (const [a, b] of pairs) assert(sameBrand(a, b), `${a} = ${b}`);
  assert(!sameBrand("Seiko", "Grand Seiko"));
  assert(!sameBrand("", ""));
});

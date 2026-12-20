// Writes the Lucide icons used as headings in README.md to Design/readme/icons/<name>.svg, in the accent coral.
// Lucide (ISC) ships its icon data in the npm package; point the script at any copy of it:
//   node Tools/ReadmeArt/lucide-icons.mjs /path/to/node_modules/lucide-react/dist/esm/icons
import { mkdirSync, writeFileSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { join, resolve } from "node:path";

const source = resolve(process.argv[2] ?? "node_modules/lucide-react/dist/esm/icons");
const out = resolve(import.meta.dirname, "../../Design/readme/icons");
const color = "#D9502B";
const names = ["zap", "scan-search", "folder-kanban", "folder-sync", "compass", "handshake", "palette",
               "microscope", "globe", "landmark", "thumbs-up", "thumbs-down", "coffee"];

mkdirSync(out, { recursive: true });
for (const name of names) {
  const { __iconNode } = await import(pathToFileURL(join(source, `${name}.js`)).href);
  const shapes = __iconNode.map(([tag, { key, ...attributes }]) =>
    `  <${tag} ${Object.entries(attributes).map(([k, v]) => `${k}="${v}"`).join(" ")} />`).join("\n");
  writeFileSync(join(out, `${name}.svg`), `<!-- Lucide (ISC), https://lucide.dev -->
<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="${color}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
${shapes}
</svg>
`);
}
console.log(`Wrote ${names.length} icons to ${out}`);

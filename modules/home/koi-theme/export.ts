// Exports koi-pool's koi themes as desktop palettes (themes.json, next to
// this file). Uses koi-pool's own theme specs and OKLCH helpers, so the
// desktop matches the koi apps. Regenerate after changing themes in koi-pool:
//
//   modules/home/koi-theme/export.sh [path/to/koi-pool]
//
// Desktop roles (all dark mode). Fills come straight from generatePalette;
// the bright accent is the theme's accent hue lifted to L 0.80, since the
// desktop puts black text on it (waybar pills, rofi selection).
import { THEMES } from "./names.ts";
import { THEME_SPECS } from "./themes.ts";
import { generatePalette, harmonyHues } from "./generate.ts";
import { deltaE, oklch } from "./color.ts";

// Red and orange fish share one hue in the dark palette, so these look like a
// theme the desktop keeps (in brackets). Left out here only; the apps keep them.
const DESKTOP_SKIP = [
  "Sanke", // Kohaku
  "Showa", // Kohaku
  "Benigoi", // Kohaku
  "Tancho", // Kohaku
  "Chagoi", // Kohaku
  "Hi Utsuri", // Kohaku / Ochiba Shigure
  "Ogon", // Kin Showa
  "Kujaku" // Kin Showa / Karasugoi
];
// Lookalike guard: same accent (ΔE < 4) on the same background (ΔE < 3).
const SAME_ACCENT = 4;
const SAME_BASE = 3;

const wrap = (h: number) => ((h % 360) + 360) % 360;
type Colors = Record<string, string>;
const out: Record<string, { blurb: string, harmony: string, fish: string[], colors: Colors }> = {};
for (const id of THEMES) {
  if (DESKTOP_SKIP.includes(id)) continue;
  const spec = THEME_SPECS[id];
  const pal = generatePalette(spec, "dark");
  const hues = harmonyHues(spec);
  const vivid = spec.vivid ?? 1;
  const accentVivid = spec.accentVivid ?? vivid;
  const pageHue = hues[spec.pageHue ?? 0];
  const accentHue = hues[spec.accentHue ?? 0];
  // Second colour (border gradient, hovers): another harmony hue, or a neighbour for one-hue fish.
  const partner = hues.find((_, i) => i !== (spec.accentHue ?? 0)) ?? wrap(accentHue + 30);
  out[id] = {
    blurb: spec.blurb,
    harmony: spec.harmony,
    fish: spec.koiColors,
    colors: {
      base: pal.canvas,
      surface: pal.surface,
      overlay: pal.surfaceAlt,
      highlight: oklch(0.42, 0.035 * vivid, pageHue),
      muted: oklch(0.58, 0.03, pageHue),
      subtle: pal.textMuted,
      text: pal.text,
      accent: oklch(0.8, 0.14 * accentVivid, accentHue),
      accent2: oklch(0.76, 0.12 * Math.max(vivid, 0.6), partner),
      pine: oklch(0.6, 0.12 * accentVivid, accentHue),
      deep: pal.accent
    }
  };
}

const names = Object.keys(out);
const lookalikes = names.flatMap((a, i) => names.slice(i + 1).flatMap(b => {
  const accent = deltaE(out[a].colors.accent, out[b].colors.accent);
  const base = deltaE(out[a].colors.base, out[b].colors.base);
  return accent < SAME_ACCENT && base < SAME_BASE
    ? [`${a} / ${b}: accent ΔE ${accent.toFixed(1)}, background ΔE ${base.toFixed(1)}`] : [];
}));
if (lookalikes.length) {
  console.error("Lookalike desktop themes (add one of each pair to DESKTOP_SKIP or retune it in koi-pool):");
  for (const l of lookalikes) console.error("  " + l);
  process.exit(1);
}
console.log(JSON.stringify(out, null, 2));

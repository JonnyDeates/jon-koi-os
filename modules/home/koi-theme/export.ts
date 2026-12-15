// Exports koi-pool's 24 koi themes as desktop palettes (themes.json, next to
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
import { oklch } from "./color.ts";

const wrap = (h: number) => ((h % 360) + 360) % 360;
const out: Record<string, unknown> = {};
for (const id of THEMES) {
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
console.log(JSON.stringify(out, null, 2));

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

// Red and orange fish share one hue in the dark palette, so these 8 would look
// like Kohaku or Kin Showa. On the desktop only (the apps are unchanged) they
// get their own accent and background from the fish: Showa and Hi Utsuri sit
// on black, Benigoi on deep red, Tancho's crown is a deeper red on a cool
// background, Sanke is pale rose, Chagoi tea brown, Ogon gold, Kujaku
// ("peacock") teal. The lookalike guard below keeps all 32 apart.
type Tweak = { accentHue: number, accentVivid: number, accentL?: number, baseHue: number, baseChroma: number };
const DESKTOP_TWEAKS: Record<string, Tweak> = {
  Showa: { accentHue: 18, accentVivid: 1.2, accentL: 0.68, baseHue: 30, baseChroma: 0 },
  Sanke: { accentHue: 20, accentVivid: 0.45, accentL: 0.86, baseHue: 40, baseChroma: 0.012 },
  Tancho: { accentHue: 22, accentVivid: 1.25, accentL: 0.72, baseHue: 250, baseChroma: 0.025 },
  Benigoi: { accentHue: 27, accentVivid: 1.15, accentL: 0.74, baseHue: 27, baseChroma: 0.075 },
  Chagoi: { accentHue: 62, accentVivid: 0.45, accentL: 0.74, baseHue: 60, baseChroma: 0.03 },
  "Hi Utsuri": { accentHue: 45, accentVivid: 1.25, accentL: 0.76, baseHue: 40, baseChroma: 0 },
  Ogon: { accentHue: 88, accentVivid: 1.1, accentL: 0.84, baseHue: 85, baseChroma: 0.045 },
  Kujaku: { accentHue: 182, accentVivid: 0.95, baseHue: 245, baseChroma: 0.04 }
};
// Lookalike guard: same accent (ΔE < 4) on the same background (ΔE < 3).
const SAME_ACCENT = 4;
const SAME_BASE = 3;

const wrap = (h: number) => ((h % 360) + 360) % 360;
type Colors = Record<string, string>;
const out: Record<string, { blurb: string, harmony: string, fish: string[], colors: Colors }> = {};
for (const id of THEMES) {
  const spec = THEME_SPECS[id];
  const pal = generatePalette(spec, "dark");
  const hues = harmonyHues(spec);
  const vivid = spec.vivid ?? 1;
  const tweak = DESKTOP_TWEAKS[id];
  const accentVivid = tweak?.accentVivid ?? spec.accentVivid ?? vivid;
  const pageHue = tweak?.baseHue ?? hues[spec.pageHue ?? 0];
  const accentHue = tweak?.accentHue ?? hues[spec.accentHue ?? 0];
  // Tweaked themes get their background family (base, surface, overlay) from the tweak.
  const fill = (l: number, c: number, fallback: string) => (tweak ? oklch(l, c, tweak.baseHue) : fallback);
  const bc = tweak?.baseChroma ?? 0;
  // Second colour (border gradient, hovers): another harmony hue, or a neighbour for one-hue fish.
  const partner = hues.find((_, i) => i !== (spec.accentHue ?? 0)) ?? wrap(accentHue + 30);
  out[id] = {
    blurb: spec.blurb,
    harmony: spec.harmony,
    fish: spec.koiColors,
    colors: {
      base: fill(0.24, bc, pal.canvas),
      surface: fill(0.27, bc * 0.7, pal.surface),
      overlay: fill(0.3, bc * 0.8, pal.surfaceAlt),
      highlight: oklch(0.42, tweak ? Math.min(bc, 0.035) : 0.035 * vivid, pageHue),
      muted: oklch(0.58, tweak && bc === 0 ? 0 : 0.03, pageHue),
      subtle: pal.textMuted,
      text: pal.text,
      accent: oklch(tweak?.accentL ?? 0.8, 0.14 * accentVivid, accentHue),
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
  console.error("Lookalike desktop themes (give one of each pair a DESKTOP_TWEAKS entry, or retune it in koi-pool):");
  for (const l of lookalikes) console.error("  " + l);
  process.exit(1);
}
console.log(JSON.stringify(out, null, 2));

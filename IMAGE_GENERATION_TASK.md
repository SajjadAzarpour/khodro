# Image Generation Task — Khodro Car Catalog

We need **11 car images** generated for an Iranian car catalog app. They fill the only photo gaps in the catalog. Follow the spec and file naming **exactly** — the app's build pipeline picks them up by filename.

## Spec (applies to every image)

- **Format:** PNG, RGBA (with transparency)
- **Size:** 1254 × 1254 px, square
- **Content:** the car as a clean **cutout on a fully transparent background** — a 3/4 front view, studio product-shot style, like a catalog page
- **No baked-in background**, scenery, ground shadow, gradient, logo, or text. The app composites each image onto its own dark studio-gradient backdrop automatically, so the car must be the only thing in the file
- Light-colored cars are fine — keep accurate paint color
- The car can sit anywhere in the frame (it gets auto-cropped), as long as it is alone and fully inside the canvas

**Suggested prompt pattern:**
> "Classic Iranian car: {CAR DESCRIPTION}, single vehicle, 3/4 front view, studio product photography, soft even lighting, isolated on a fully transparent background, PNG with alpha, no shadow, no floor, square composition"

## The 11 images

| # | File name (exact) | Car to draw |
|---|---|---|
| 1 | `Iran_Khodro_Dena.png` | Iran Khodro **Dena** — base sedan, early model circa 2011 (original Dena, NOT Dena Plus) |
| 2 | `Iran_Khodro_Soren.png` | Iran Khodro **Soren** — original sedan (EF7 engine era, NOT Soren Plus) |
| 3 | `Iran_Khodro_Runna.png` | Iran Khodro **Runna** — pre-facelift small sedan (NOT Runna Plus) |
| 4 | `Iran_Khodro_Arisan.png` | Iran Khodro **Arisan** — 1st-generation single-cab light pickup truck (2006–2015) |
| 5 | `Iran_Khodro_Peykan_Vant.png` | **Paykan pickup** (وانت پیکان) — the classic Hillman Hunter-based Iranian loadside ute |
| 6 | `Zamyad_Padra.png` | **Zamyad Padra** — 4×4 crew-cab pickup, original pre-Plus version |
| 7 | `Saipa_Jyane_602.png` | **Saipa Jyane 602** — 1960s Iranian-built Fiat-600-derived tiny vintage sedan |
| 8 | `Saipa_701_Caravan.png` | **Saipa 701 Caravan** — 1970s vintage light pickup truck |
| 9 | `Saipa_Quick_S.png` | SAIPA **Quick S** — the sedan (booted) variant of the Quick hatchback, small modern city car |
| 10 | `Bahman_Mazda_626.png` | **Mazda 626** sedan as assembled by Bahman Motor in Iran (1990s GE/GD generation) |
| 11 | `Pars_Khodro_Roniz.png` | **Pars Khodro Roniz** — double-cab pickup based on the Nissan Frontier D22 |

Note: cars 1–4 and 6 are "pre-facelift/original" variants — their Plus/facelift siblings are already illustrated in the catalog and must NOT be used as references.

## Where to place each file

Each image goes inside its own existing folder at the repo root, named `Cars/<ID>/`, with the filename `<ID>.png` — identical to the folder name. Example: `Cars/Iran_Khodro_Dena/Iran_Khodro_Dena.png`.

```
Cars/Iran_Khodro_Dena/Iran_Khodro_Dena.png
Cars/Iran_Khodro_Soren/Iran_Khodro_Soren.png
Cars/Iran_Khodro_Runna/Iran_Khodro_Runna.png
Cars/Iran_Khodro_Arisan/Iran_Khodro_Arisan.png
Cars/Iran_Khodro_Peykan_Vant/Iran_Khodro_Peykan_Vant.png
Cars/Zamyad_Padra/Zamyad_Padra.png
Cars/Saipa_Jyane_602/Saipa_Jyane_602.png
Cars/Saipa_701_Caravan/Saipa_701_Caravan.png
Cars/Saipa_Quick_S/Saipa_Quick_S.png
Cars/Bahman_Mazda_626/Bahman_Mazda_626.png
Cars/Pars_Khodro_Roniz/Pars_Khodro_Roniz.png
```

## After the images are placed

Run these two commands from the project root to wire them into the app (no code changes needed):

```bash
python tools/build_images.py      # composites the PNGs -> 720px JPEGs in assets/images/cars/
python tools/build_cars_json.py   # adds the "image" field to cars.json
```

Reference examples of the expected look: any existing file in `Cars/<Other_ID>/<Other_ID>.png` (e.g. `Cars/Iran_Khodro_Tara/Iran_Khodro_Tara.png`) — 1254×1254 RGBA, transparent corners.

# 0096: A scan lens, and a page for the name

## Decision

- One view, `ScanSceneView`, runs from the shutter to the price, so the watch stays on screen and only the words change.
- The photo sits in a round lens. Sixty minute marks light in order, slow near the 56th, and fill only when the answer arrives.
- The found page shows the name and waits for a tap. The price is the next page.
- The lens opens into the whole watch when a clean picture is ready. A late picture opens it in place. No picture is drawn before the model is known.
- The flow is always on the green stage, in Light mode too.
- The maker and model share one size of Instrument Serif. Supporting text is 17 pt on the found page and 16 pt on the price page.

## Why

- A new picture takes about 16 s after the name. Separate pages give it time to arrive.
- A wrong name is caught before its price is read.
- The lens is a crop, not a cutout. On 23 test photos, only about 14 on-device cutouts were clean: wrist shots kept an arm and close-ups had ragged edges.
- A small maker name and caption under a 50 pt model looked uneven.

## Consequences

- `BuildingCollectionView`, the reel, and the Daylight scan page are gone. This replaces the scan page layout in 0076.
- A scan has one more tap before Confirm Watch.
- Unlisted watches still go straight to Confirm Watch, where the person checks the name.

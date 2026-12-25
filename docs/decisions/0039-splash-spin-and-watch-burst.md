# 0039. Splash cube bursts into watches and closes again

Date: 2026-12-24

## Status

Accepted

## Context

`SplashOverlay` held the Soft Tuck cube for 0.6 s, then faded. The bundled `watch-<slug>` cutouts are front views, so turning them in 3D looked flat. Stacking copies for thickness looked like a slab.

## Decision

- Hold the cube still for 0.2 s while iOS crossfades `UILaunchScreen` into the app. Moving sooner shows two cubes.
- Wind back, spin two turns, rattle, then split `LaunchLogo` along the transparent gaps between its three faces at 1.24 s.
- Throw 14 watches out at 1 s on a damped spring with staggered curved paths. They overshoot, settle by 1.65 s, stretch outward at 1.75 s, then snap into the cube by 2.3 s. Plain ease curves looked weightless.
- Rest on the plain logo for 1.5 s after it settles, then fade. The splash ends at 4.5 s.
- Ship 14 `splash-<slug>` angled views, AI-generated from the front cutouts, each with its own camera angle and strap shape. Use them only in the splash. Small dial text can be wrong, so do not enlarge them or use them as product images.
- Scatter the watches with positions packed from their real outlines so none overlap at full spread.
- Decode the images and prerender their shadows in parallel while the cube spins, so the clock starts at once and the burst does not drop frames. A decode slower than the 1 s spin holds the closed cube until it finishes.
- Keep the choreography in `SplashBurst` as pure functions of elapsed time.
- Reduce Motion keeps the 0.6 s hold and plain fade. `-UITestMode` still skips the overlay.

## Consequences

- Every cold start shows the splash for about 4.5 s, up from about 0.8 s.
- The app bundle gains about 4.2 MB of source images.
- `WatchAppTests` grows from 183 to 187.

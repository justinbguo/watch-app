# 0086: The camera shows when a watch is in frame, and models may carry a curated fact

Status: proposed December 31, 2026. Not deployed.

## Decision

- Add Watch and WristShot cameras run on-device Vision saliency on live frames. When a subject fills at least 4% of the frame, the reticle stroke turns emerald. Feedback stays on the phone and aims under 300 ms.
- `watch_models.fun_fact` is an optional curated sentence. A sure scan returns it when present. The scan result shows it under the name. This unit adds no AI-generated facts.

## Consequences

- Simulator has no camera, so the indicator stays off there.
- A model with no fact looks the same as today.

# 0076: One page for the price, one for the owner

Status: accepted December 30, 2026. Extends 0057, 0072 and 0074.

The reel stuttered while a scan waited for its answer. The result page showed a small watch above a full sheet, and Confirm Watch then repeated the watch, estimate, sources, and links. All note tags sat in one long list.

## Decision

- **The reel runs on one clock.** It used to wait in separate 0.4 second animations, and each join dropped frames. `WatchReel` now places finished pictures from the elapsed time (`ReelMotion`), then slows evenly from the same speed. The dot wave runs in Core Animation.
- **The app asks for 120 Hz.** `CADisableMinimumFrameDurationOnPhone` was missing, so iOS held every animation to 60.
- **The result page is about the price.** One green page, a watch as large as the text allows, and the price under it. The white sheet, the trend line, and the four-fact row are gone. The labels stay on the watch.
- **Confirm Watch is about the owner.** It has a thumbnail, then price paid, condition, extras, origin, and tags. The estimate, its sources, the report, the reference question, and the collection total are not repeated. A watch we do not list skips the result page, so it keeps its estimate here.
- **Condition is a real field.** The chips save `Watch.condition`, which Watch Detail and Edit Watch already use. Tags stay in the note text, so saved watches need no change.

## Evidence

Simulator, Debug build, a scripted 9 second scan, 3 runs each (`perf-reel.sh`):

| | Before | After |
|---|---|---|
| Main thread busy while the reel waits | 27.4%, 27.5%, 26.7% | 2.8%, 2.9%, 3.4% |
| Late frames (over 25 ms) in the whole scan | 23, 17, 24 | 5, 4, 5 |

The late frames that remain are at the start, when the answer arrives, and when the page changes. One run of each set also has a long frame where the profiler attached. A temporary frame counter gave the late frames, so the script prints only the busy time. The simulator runs at 60 Hz, so 120 Hz is not measured.

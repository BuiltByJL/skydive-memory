# What has been tested

Run `./test.sh` on a Mac with Xcode Command Line Tools. Temporary profiles exercise project matching, conflicts, source edits, storage recovery, app sequence prediction, masking, draft review, export detection and window geometry. Test windows appear briefly. The UI check renders eight views with sample data. Menu discovery tests inject actions. They do not establish that every app or OS version delivers real Accessibility events.

Run `./bench.sh` for a synthetic comparison of memory updates on the main thread. It excludes background disk completion and Skydive itself. The project tests also time 1,000 short queries. Those timings cover local code only.

## Why there is no speed claim

In four exploratory transfers, all 32 selected items were correct. Only one run produced a visible learned hint. The operator already knew the next step. The sheets were visible early, dictation overlapped some runs, and input methods varied. These observations do not establish a speedup or a maximum slowdown.

A better test uses a reference the operator would otherwise need to open. Keep the prompt identical, reveal fresh work at the start, alternate conditions in randomized pairs and measure accuracy on the first saved answer alongside time to a correct answer. Log a generated hint separately from evidence it was read.

## Reproduce the walkthrough

On macOS run `./tools/demo.sh` and then `./tools/media.sh` with FFmpeg installed. The scripts render the SwiftUI app with [sample guides](../examples), animate a sequence of lookups and create a silent square video under build. These are staged app demonstrations. The playback speed is illustrative. No Skydive session is recorded.

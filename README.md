# Skydive Memory

**12 decks. 12 PDFs. Which three need attention?**

A local Mac menu bar companion for people who export files with [Skydive](https://learn.chatgpt.com/docs/features/skydive) or by hand. It learns matching source and export names in folders you choose. When a matching export disappears or falls behind its source, the **SM** menu shows a possible gap.

Independent source beta · macOS 14+ · No API key or account required for the watcher

## Try it in a minute

With recent Xcode Command Line Tools installed, inspect the scripts and run

```sh
git clone https://github.com/BuiltByJL/skydive-memory.git
cd skydive-memory
./test.sh
./build.sh
open "build/Skydive Memory Beta.app"
```

Click **SM → Try the 12-Deck Demo**. This in-memory simulation uses the same rule engine as the watcher. Two unrelated PDFs camouflage the missing exports. One deck has changed since its PDF was saved.

| Demo finding | Evidence |
| --- | --- |
| Deck 4 | The deck was saved after its PDF |
| Deck 6 | No matching PDF in Review |
| Deck 10 | No matching PDF in Review |

Choose **Simulate Re-export** to see all three flags clear. This is a synthetic test. Real-world accuracy and any effect on Skydive performance are unmeasured.

## Try a real folder

1. Pick **SM → Watch Project Folder**. Choose a small project in your home folder with Drafts and Review subfolders. Wait until the menu says Watching. Existing files form the baseline.
2. Save Drafts/April.pptx, then export Review/April.pdf within ten minutes. Repeat for May. Use distinct names and save in order. You can use DOCX and PDF too.
3. Save Drafts/June.pptx. After a minute plus one scan, check **SM → View Export Check** for the expected PDF and the examples behind the rule.
4. Export Review/June.pdf. The flag should clear by the next scan. Edit June again and the old PDF can trigger a new warning.

Select **Ignore Pattern** to suppress an unwanted rule. **Pause Learning** stops scans. Resume sets a fresh baseline. **Stop Watching and Forget** removes the watch entry, generated report, rules and suppression list for that project. It preserves project files and any manually written notes. To start at login, move the built app to Applications before opening it and choose **Launch at Login**. Disable that option before uninstalling. Quit and remove the app to uninstall.

## How it learns

Two distinct matching stems establish a rule for a source folder, destination folder and pair of extensions. Repeated autosaves of one file count once. Examples must occur within a ten-minute window, in order, with one eligible source. The watcher polls every 15 seconds, waits 60 seconds before flagging a save and checks up to 100 recent source paths against learned rules. See the [extension lists and limits](Sources/main.swift).

A newer PDF might still be wrong. A missing PDF might be intentional. Renamed exports, different casing, package documents, simultaneous saves, preserved timestamps, sleep and batches over 30 changed files per scan can all produce misses or noise. Large trees over 20,000 entries stop the scan. Use focused subfolders. The beta excludes .key files, hidden items, symlinks and several build and sensitive paths.

## Privacy and boundaries

- Starts with no selected folders. Reads names and modification dates from **all apps** in selected trees. It cannot distinguish a Skydive session from a manual edit. It never edits project files, uploads data, records your screen or reads project document contents.
- Local plaintext state lives in `~/Library/Application Support/Skydive Memory/`. Paths can be sensitive. Avoid confidential folders. The watcher keeps 10 recent saves, up to 100 source paths and 100 rules with up to three examples each. It prunes observations older than 30 days during scans. Pausing or quitting stops pruning. Folder choices and ignored patterns persist until forgotten.
- The SM report is a snapshot. Reopen for the latest state. Verify the actual files before acting. No automatic export, sending, deletion or publishing.
- This is an independent project. It has no access to Skydive's internal memory or session feed. It does not require changes to Skydive settings. No affiliation with OpenAI.

## Optional Codex skill

Copy [skydive-memory](skydive-memory) into your personal Codex skills directory if you want Codex to check the local report. Avoid replacing an existing skill. In a new chat, try “Use $skydive-memory to verify the latest exports in this project.” This shares relevant file context with your Codex session. The skill also supports optional handwritten handoffs. The menu bar watcher runs on its own.

## Help test the beta

[Report a missed export or false alarm](https://github.com/BuiltByJL/skydive-memory/issues/new). Include the macOS version, anonymized source and destination patterns, approximate save order, and what the menu showed. Please omit private files, paths and screenshots containing real client data.

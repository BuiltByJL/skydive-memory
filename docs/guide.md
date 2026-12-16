# Skycall

A small macOS companion for people who repeat the same steps across apps. Open the brain icon in the menu bar. Close the dashboard to keep it running, or use the power button to quit.

![Two sample projects](media/projects.png)

## Try project lookup

1. In **Projects**, click a sample to see a fictional guide. Choose **Add project** to connect your own. Pick Markdown or text guides, give the project a name and add a few distinctive aliases. Folder connections supply only immediate file names.
2. Type a short request with one project name or alias, then choose **Look up**. Skycall shows up to four ranked passages. Check the file name and original before using a fact. Mixed or unrecognized project names return no passages.
3. Add a short, non-sensitive rule for a project. Select **Review setup** and inspect the text. In [ChatGPT’s Skydive settings](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac) choose **Edit** beside **Custom instructions** and append the setup. Replace that text after changing or disconnecting a rule.
4. Try a request that needs a detail from one guide. When available, Control–Option–Command–K opens lookup. If the shortcut conflicts, open Projects from the menu bar. Skydive can miss on-screen cues. Skycall cannot hear requests or inject files into Skydive.

Use a simple read-only test first. Ask which document describes a routine and have Skydive identify the file without opening other records. Check the answer against the source.

## What stays on this Mac

Each profile stores a name, aliases, paths and an optional rule. Guides stay in place. The reader checks for edits during each lookup, with a 128 KiB limit per UTF-8 source, up to eight guides and four folders. It considers the first 1,024 non-empty lines, up to 512 characters per line and up to 256 directory entries. Snippets can be truncated. Select the latest source yourself when a new filename replaces an old version. The matcher uses words and aliases, not an AI model. It cannot resolve contradictory instructions or determine the newest authoritative fact.

The app masks some recognizable secrets. It can still display personal information. Keep sensitive records out of connected sources. Visible passages may be read by screen-sharing tools or Skydive. Results clear after three minutes, closing the window or navigating away. Copying setup puts the displayed rules and lookup instructions on the clipboard. Pasting into another service shares that text with the service. Nothing runs automatically from a draft.

## Choose what runs

- **Memory** learns sequences among selected apps across all Mac use, including outside Skydive. Hints are visible to others viewing your screen.
- **Skills** starts off. Discovery needs Accessibility access and recognizes a limited set of menu commands in Notes, Preview and TextEdit. Try two repetitions of three supported commands. Some shortcuts and apps emit no menu notification. Review drafts before using them. To reuse a reminder, choose a learned sequence in the viewer and approve a short generic label. Deleting the draft leaves the label in place until you clear it.
- **Guard** warns when the active TextEdit window changes. Verify file path requires Accessibility. Warnings cannot prevent typing or pasting.
- **Speed** uses Accessibility to arrange the front Preview and TextEdit windows on the display containing most of TextEdit. Use Restore before quitting. Skip setup for a one-pass task.
- **Exports** checks names and dates in chosen folders for missing or stale exports. Avoid selecting sensitive folders. Pausing Memory leaves other tools running.

Skycall keeps settings and drafts in `~/Library/Application Support/Skydive Brain` and export history in `~/Library/Application Support/Skydive Memory` so upgrades keep your existing data. The app does not send these to a server. Accessibility is a broad system permission. Only grant it if you want a feature that requires it.

## Local beta

Requires macOS 14 or later. The public release is source only. Run these commands from the repository root with Xcode Command Line Tools installed. The build uses an ad hoc signature by default.

```sh
./test.sh
./build.sh
./bench.sh
./package.sh
```

The tests use temporary data and briefly show test windows. The benchmark measures main-thread memory processing over 1,000 synthetic events. It excludes background disk completion, Accessibility work and Skydive itself. No end-to-end speed increase has been established. Before distribution, test live menu delivery, warning behavior, multi-display restore and repeated matched Skydive runs, then sign and notarize.


For public distribution the build and package scripts accept BRAIN_SIGN_IDENTITY. The optional notarization path also needs BRAIN_NOTARY_PROFILE and the explicit command `./package.sh build --notarize`. That command submits the disk image to Apple. Local builds do not submit it.

Design review used Damir Sokolovsky’s [Unslop](https://heydamir.design/unslop) guidance, CC BY 4.0.

## Disconnect or remove

Use the menu beside a project to edit sources or disconnect it. Disconnecting preserves original documents. Remove any old setup text separately in Skydive. To clear learned app routes, choose **Memory → Forget sequences**. Stop menu discovery and use the draft viewer to locate drafts in Finder. Clear approved reminders separately. Use **Forget** in Exports for each watched folder you want to stop watching.

Quit the app before removing it. If removing local data, back up any drafts and handwritten notes you want to keep from the two Application Support folders first. Other versions of Skydive Memory can use the same export data. Revoke Accessibility access in System Settings if you granted it.

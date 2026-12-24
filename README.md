# Skycall

<a id="skydive-brain"></a>

**Project memory for Skydive on Mac.** Keep your instructions in the files you already use. Skycall finds the relevant lines and shows where they came from.

[![Mac beta checks](https://github.com/BuiltByJL/skydive-memory/actions/workflows/mac.yml/badge.svg)](https://github.com/BuiltByJL/skydive-memory/actions/workflows/mac.yml)
[![License MIT](https://img.shields.io/badge/license-MIT-086b62)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-24333c)](#install-from-source)

[Download source ZIP](https://github.com/BuiltByJL/skydive-memory/archive/refs/heads/main.zip) · [Install](#install-from-source) · [15-second demo](https://github.com/BuiltByJL/skydive-memory/releases/download/v0.5.1-beta.1/Skycall.mp4) · [Skydive setup](#connect-skydive) · [Codex skill](#pick-up-where-you-left-off-in-codex) · [Privacy](#what-skycall-can-see)

## Same deck. Two different audiences.

The client gets a PDF without speaker notes. Your team needs the notes and the revision date. You wrote both rules down weeks ago. Which file were they in?

Press **⌃ ⌥ ⌘ K** and type `Studio client`. Change one word to `Studio internal` and watch the result switch.

![Skycall finds the client PDF rule, then the internal review rule in the same Studio guide](docs/media/studio.gif)

Both answers come from [three lines in Studio.md](examples/Studio.md). Connect your own `CLAUDE.md`, `AGENTS.md` or plain text guide once. (Not one inside a hidden folder such as `~/.claude`: Skycall never reads those.) Edit the original and Skycall checks for changes the next time you search.

**For the next client review**, copy the rule into [Skydive’s custom instructions](#connect-skydive). Then try asking *“What should I send the Studio client?”* You choose what leaves your Mac. If the rule changes, update the copy in Skydive too.

## Install from source

**0.5.1 public beta** · macOS 14 or newer · Xcode Command Line Tools · No API key for local lookup

Clone the repository, review the build script, then build and open the app.

```sh
git clone https://github.com/BuiltByJL/skydive-memory.git
cd skydive-memory
./build.sh
open "build/Skycall.app"
```

Prefer a ZIP? [Download the source](https://github.com/BuiltByJL/skydive-memory/archive/refs/heads/main.zip), unzip it and run the last two commands in that folder. This beta builds locally. There’s no notarized download yet.

<details>
<summary>Upgrading from Skydive Memory 0.1?</summary>

Quit the old watcher before starting Skycall. The **Exports** tab uses the same watch list and learned export history. Keep your existing handwritten notes. The [original release](https://github.com/BuiltByJL/skydive-memory/releases/tag/v0.1.0-beta.1) and [legacy note skill](skydive-memory) remain available.

</details>

## Try the example

1. In **Projects → Add project**, name the project **Studio**. Choose **Add guides**, select [Studio.md](examples/Studio.md) from the examples folder and save.
2. Search for `Studio client`, then `Studio internal`. Check the two results against the guide.
3. Add **College** with [College.md](examples/College.md). Search for `College robotics` to find the file that tracks club hours.
4. Try `College Studio`. With two projects in the query, Skycall withholds both sets of excerpts so you can choose one.

<details>
<summary>Watch the lookup switch between College and Studio</summary>

![Local lookup finds a robotics log and a client export rule](docs/media/lookup.gif)

</details>

<details>
<summary>See the project list</summary>

![Two connected projects in the native macOS app](docs/media/projects.png)

</details>

## Connect Skydive

[Skydive](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac) can guide you through a task or work across apps on your Mac. Skycall is an independent companion. Local lookup works on its own.

1. Add an optional short rule to a project. Leave out private details.
2. Choose **Review setup**. Read the exact text, then select **Copy setup**.
3. In ChatGPT, open Skydive settings and append the text to **Custom instructions**. Update that copy when you change a rule.

Try asking *“For Studio, what should I send for client review? Tell me which guide says so. Don’t change or send anything.”*

The setup gives Skydive short rules and a shortcut for looking up details. You can also press **Control + Option + Command + K** yourself. Skydive may miss a lookup or a visible suggestion. Skycall has no direct access to spoken prompts or Skydive’s internal memory. We haven’t established a speed improvement.

## Pick up where you left off in Codex

You were moving between a PDF in Preview and a checklist in TextEdit when a call came in. Back at your Mac, ask Codex *“What’s my usual next step?”*

With **Memory** enabled for those apps, Skycall can recognize a repeated sequence. The optional [Codex skill](skills/skydive-brain) checks for a recent suggestion. It can point you back to TextEdit, but the app sequence alone can’t identify the right checklist or authorize an edit.

<details>
<summary>Install the optional skill from this checkout</summary>

After building Skycall, run these commands from the repository root. The copy stops if the destination already exists.

```sh
skills_dir="${CODEX_HOME:-$HOME/.codex}/skills"
mkdir -p "$skills_dir" &&
  mkdir "$skills_dir/skydive-brain" &&
  cp -R skills/skydive-brain/. "$skills_dir/skydive-brain/"
```

Restart Codex and ask `$skydive-brain What’s my usual next step?` while a suggestion is active. The skill keeps its original folder name for compatibility. It reads the current suggestion only.

</details>

<a id="what-brain-can-see"></a>

## What Skycall can see

| Feature | What it uses | What you get |
| --- | --- | --- |
| Projects | Selected text guides and immediate filenames in selected folders | Up to four excerpts from one project |
| Memory | Switches between apps you select | A next-app hint or a way back after an interruption |
| Skills · experimental | Supported menu choices in Preview, Notes and TextEdit | A draft to review and an optional reminder you approve |
| Guard and Speed | Window information and optional Accessibility access | A TextEdit destination warning or reversible window arrangement |
| Exports | Names and modification dates in chosen folders and subfolders | Possible missing or outdated exports |

**Start with sample data.** Lookup runs locally. Anyone who can see your screen can see results, including Skydive when active. Masking is incomplete. Review anything you copy. The [user guide](docs/guide.md) covers storage, permissions, limitations and removal.

<details>
<summary>Preview skill discovery without Accessibility access</summary>

Open **Skills → Try example → View drafts**. Two simulated TextEdit runs produce a draft. Review it before use. Skycall never runs it automatically.

![The Skills tab with a simulated draft](docs/media/skills.png)

</details>

## Build with us

[Contribution guide](CONTRIBUTING.md) · [Testing and limits](docs/testing.md) · [Release notes](CHANGELOG.md) · [MIT license](LICENSE)

The most useful feedback is a small example of a rule you repeatedly have to explain. [Share a fictional workflow](https://github.com/BuiltByJL/skydive-memory/issues/new?template=workflow.yml) without real client, school or account data.

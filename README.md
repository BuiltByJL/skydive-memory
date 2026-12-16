# Skycall

<a id="skydive-brain"></a>

**Project memory for Skydive.** Skycall is a Mac menu bar app that finds the rules you’ve already written in Markdown or plain text. Search by task, check the source and choose what to share with Skydive.

[![Mac beta checks](https://github.com/BuiltByJL/skydive-memory/actions/workflows/mac.yml/badge.svg)](https://github.com/BuiltByJL/skydive-memory/actions/workflows/mac.yml)
[![License MIT](https://img.shields.io/badge/license-MIT-086b62)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-24333c)](#install-from-source)

[Try the example](#try-the-example) · [Install](#install-from-source) · [Connect Skydive](#connect-skydive) · [Privacy](#what-skycall-can-see) · [Report a problem](https://github.com/BuiltByJL/skydive-memory/issues/new/choose)

![The running Mac app finds a robotics log in College.md, then looks up a client export rule in Studio.md](docs/media/lookup.gif)

*Two fictional projects in the real app. [Static view](docs/media/lookup.png) · [Example files](examples)*

## The problem

“Which file has my robotics hours?” and “Does the client get speaker notes?” are both questions I’ve already answered somewhere. The hard part is remembering where.

Skycall lets you connect the guides you maintain, including `CLAUDE.md`, `AGENTS.md` and plain text. Type a project name or alias and a few keywords. You get the matching lines, their source filenames and a way to reveal the original in Finder. When two projects match, Skycall asks you to choose.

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

1. Open **Projects → Add project**, name it **College**, and use **Add guides** to choose [examples/College.md](examples/College.md). Save the project.
2. Look up `College robotics`. You should see `robotics_log_v2.md` in a passage from College.md.
3. Add **Studio** with [examples/Studio.md](examples/Studio.md). Look up `Studio client`. The client gets a PDF without speaker notes.
4. Try `College Studio`. Skycall should show neither project's excerpts.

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

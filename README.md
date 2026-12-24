<p align="center">
  <img src="macos/AppIcon.iconset/icon_256x256.png" width="128" height="128" alt="Curio app icon">
</p>

<h1 align="center">Curio</h1>

<p align="center"><b>Search your photo folders by describing them, then sort them with a chain of plain-language filters. On-device, no account.</b></p>

<p align="center">
  <a href="https://github.com/ElectricGoal/curio/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/ElectricGoal/curio"></a>
  <a href="https://github.com/ElectricGoal/curio/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/ElectricGoal/curio/total"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-only-black">
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/license-MIT-blue"></a>
</p>

<p align="center"><img src="docs/images/demo.gif" width="800" alt="Adding an album to Curio: it indexes itself, suggests searches that fit the album, and typing &quot;city at night&quot; brings night skylines to the top"></p>

A native macOS app for curating your images: browse any folder, find a picture by describing it, narrow a folder down with a chain of filters, and clear out duplicates. Everything runs on your Mac's GPU, works offline once its models are downloaded, and your photos never leave your Mac.

## Filter in steps

<p align="center"><img src="docs/images/filter.gif" width="800" alt="Building a filter chain in Curio: keeping &quot;a photo of a dog&quot; takes 88 photos to 16, removing &quot;a painting or drawing&quot; leaves 13, and a vision model that looks at each photo keeps the 6 where a dog is lying down; then one photo's trace through the steps, and Copy 6 images"></p>

Sorting a folder is rarely one search. The **Filter** page is a chain of steps written in plain language and run top to bottom: each step **keeps** or **removes** the photos it describes and passes the rest on, until what is left is what you wanted.

- **Every step shows its work.** Each one says how many photos went in and how many it took out ("88 → 16 · 72 out"). Click a step to see what is left after it, or what it removed.
- **Instant by default, careful where it has to be right.** A step normally matches its description against the search index, which takes no time. Switch a step to a vision model ([Liquid d1-2B](https://huggingface.co/LiquidAI/d1-2B)) and it looks at each remaining photo and answers yes or no. In the demo above, matching "a dog lying down" by description kept 10 of the 13 photos, among them a sign and a dog standing on a beach; looking at each one kept 6.
- **Looking is paid for once.** It takes about a third of a second per photo on an M4 and starts only when you press **Look Now**. Answers are kept with the folder, and later steps that use the same model are answered in the same pass.
- **Trace any photo.** Click a photo to see what each numbered step decided about it and why: how well it fitted the description, or how sure the model was.
- **Send the result to a folder.** Copy or move what is left; nothing is overwritten, a move can be put back, and the chain is remembered for next time.

More in the [guide](docs/GUIDE.md#filter-in-steps).

## Install

Requires an **Apple Silicon** Mac (M1 or later) with **macOS 14** or later. Intel Macs are not supported.

```bash
curl -fsSL https://raw.githubusercontent.com/ElectricGoal/curio/main/scripts/install.sh | bash
```

This downloads the latest release and installs it to `/Applications` ([install.sh](scripts/install.sh)). Run it again to update; it replaces the app and keeps your settings, models and indexes. To uninstall, move `/Applications/Curio.app` to the Trash.

The app is about a 7 MB download and 40 MB installed. On first launch Curio asks which search model to download — **MobileCLIP-S4** (recommended, about 890 MB) or the lighter **CLIP ViT-B/32** (about 300 MB). You can browse right away and choose **Not Now** to download later. An interrupted download keeps the files it finished; start it again to continue. After that, Curio needs no network.

<details><summary>Why a script? Installing from the disk image instead</summary>

Curio is not signed with an Apple Developer ID, so macOS cannot verify it, and how you install it depends on your macOS version. Download `Curio-<version>-arm64.dmg` from the [latest release](https://github.com/ElectricGoal/curio/releases/latest).

**macOS 14 to 26.** Open the disk image and drag **Curio** to **Applications**. The first time you open it, macOS refuses: go to **System Settings › Privacy & Security**, scroll to the message about Curio, and choose **Open Anyway**. (Or run `xattr -dr com.apple.quarantine /Applications/Curio.app` once.)

**macOS 27 and later.** Dragging Curio to Applications fails with "Could not install — This Mac could not verify the app, so nothing was installed." Use the script above, or give it a disk image you already downloaded: `bash install.sh ~/Downloads/Curio-0.0.7-arm64.dmg`.

</details>

<details><summary>By hand, without the script</summary>

```bash
hdiutil attach ~/Downloads/Curio-*-arm64.dmg
ditto /Volumes/Curio*/Curio.app /Applications/Curio.app
hdiutil detach /Volumes/Curio*
xattr -dr com.apple.quarantine /Applications/Curio.app   # clears the "downloaded from the internet" mark
open /Applications/Curio.app
```

</details>

## Features

- **Search by meaning**: type "a quiet beach at sunset" or "receipts" and results update as you type, or search by example image (or by one part of a photo) and steer it with words ("at night", "-people").
- **Filter in steps**: a chain of keep/remove steps by description, each showing what it took out, with an optional vision model that looks at each image when a step has to be right; trace any photo through the chain, then copy or move the result to a folder ([above](#filter-in-steps)).
- **Find duplicates**: identical files, re-saves and similar shots, with the best shot marked to keep; extras go to the Trash. Check a camera card or Downloads against an album and copy in only what is new.
- **Clean Up**: gathers screenshots, memes, receipts, blurry and dark shots for you to review and remove in one step.
- **Tags** that stay current as you add photos: Curio tags photos on its own, and you can add your own tags (from a search, or by describing what they gather), then rename, hide, pin or remove any of them; tags are shared across albums.
- **Index once, stay current**: once a search model is installed, a new album of up to 5,000 images indexes itself; pause, quit or unplug mid-index and nothing is lost; updates read only new or changed files.

Text searches take about 8 ms and indexing runs at about 33 images a second with MobileCLIP-S4 on an M4 ([benchmarks](docs/BENCHMARKS.md)).

The full manual is in **[docs/GUIDE.md](docs/GUIDE.md)**; the models, their sizes and their sources are in **[docs/MODELS.md](docs/MODELS.md)**.

## Screenshots

| Search by description | Duplicates | Filter chain with a photo's trace (dark mode) |
|---|---|---|
| <img src="docs/images/search.jpg" alt="Results for &quot;dog on a sofa&quot;, dogs first"> | <img src="docs/images/duplicates.jpg" alt="Near-identical groups, each with one copy marked Keep and the others Trash"> | <img src="docs/images/filter-dark.jpg" alt="A three-step filter chain keeping photos of dogs lying down, with one photo's trace through the steps, in dark mode"> |

Shown with MobileCLIP-S4, and Liquid d1-2B for the filter step that looks at each photo, on a sample of public-domain images ([credits](docs/images/CREDITS.md)).

## Why Curio

- **Apple Photos** searches only photos imported into the Photos library. Curio works on any folder, including external drives, and leaves your files where they are.
- **Cloud photo services** search well but upload your photos to someone else's servers. Curio runs everything on your Mac's GPU; the network is used only to download a model.
- **Limits:** Apple Silicon only (no Intel), macOS 14 or later, and builds are not signed with an Apple Developer ID. Curio does not read the Apple Photos library.

## Roadmap

- Homebrew cask
- In-app updates
- Apple Photos library support

## Where your data lives

- **Search indexes** stay with your photos: one file in each folder's hidden `.curio` directory. Delete it to remove the index; your photos are never touched. Answers from careful filter steps are kept in a second file beside it.
- **Settings and downloaded models** live in `~/Library/Application Support/Curio`.

## Troubleshooting

- **"Curio would like to access files on a removable volume"**: shown when your photos are on an external drive. Choose **Allow**. If you chose Don't Allow, turn it on under System Settings › Privacy & Security › Files and Folders.
- **The first search or index with a model is slow**: the first time a model is used, macOS prepares it for your Mac's GPU (about 25 seconds for MobileCLIP-S4 and 8 for CLIP ViT-B/32 on an M4). After that it loads in a fraction of a second.

## Build from source

See also [CONTRIBUTING.md](CONTRIBUTING.md).

Requires Apple Silicon, macOS 14 or later, Xcode 26.4 or later with its Metal toolchain (`xcodebuild -downloadComponent MetalToolchain`), and [`uv`](https://docs.astral.sh/uv/).

```bash
bash scripts/convert-models.sh   # once: prepares the search models
bash scripts/launch.sh           # builds and opens dist/Curio.app
```

The build is plain `swift build`. MLX's GPU shaders are the one thing that cannot compile, so `scripts/build-mlx-shaders.sh` compiles them into `mlx.metallib`, which the build scripts place inside the app.

The decision model runs on Swift code in `macos/Sources/CurioKit/Engine/Decision`, written from [mlx-vlm](https://github.com/Blaizzy/mlx-vlm)'s implementation. To check it against that reference, download Liquid d1-2B (8-bit) in the app's Settings, then (for the 4-bit build: `D1_REPO=LiquidAI/d1-2B-MLX-4bit bash scripts/d1-reference.sh d1-2b-4bit`):

```bash
bash scripts/d1-reference.sh     # writes the reference's tokens, tensors and answers
bash scripts/check.sh            # the tests compare the Swift model with them
```

## License

MIT. MobileCLIP-S4's weights are published by Apple under its own [research licence](https://huggingface.co/apple/MobileCLIP-S4); Curio downloads it from a public copy, so read that licence before using or redistributing it.

Liquid d1-2B is published by Liquid AI under the [LFM Open License v1.0](https://huggingface.co/LiquidAI/d1-2B/blob/main/LICENSE), which does not license commercial use by an organisation with annual revenue of $10 million or more. Curio downloads it from Liquid AI and keeps the licence file with it. The code that runs it is adapted from mlx-vlm (Apache-2.0) and from the reference code shipped with the model.

# Models

Curio uses two kinds of model, both running on your Mac's GPU inside the app. None ships with the app; each is downloaded once, on request, and checked file by file.

## Search models

- Uses **MobileCLIP-S4** by default for the best search quality (about 890 MB). The lighter, faster **OpenAI CLIP ViT-B/32** (about 300 MB) is available too; download, switch or remove either in **Settings** (the gear at the right of the footer, or ⌘,).
- Both are downloaded from [huggingface.co/ElectricGoal/curio-models](https://huggingface.co/ElectricGoal/curio-models), and each file is checked against its checksum. Settings says where each model is downloaded from, with a link to the page listing its files.
- Each folder remembers the model it was indexed with. Switching models only affects new indexes, or a **Rebuild Index** from the ⋯ menu; cancelling a rebuild keeps the old index.
- The first time a model is used, macOS prepares it for your Mac's GPU (about 25 seconds for MobileCLIP-S4 and 8 for CLIP ViT-B/32 on an M4). After that it loads in a fraction of a second. See [BENCHMARKS.md](BENCHMARKS.md).
- To build them yourself from the PyTorch weights: `bash scripts/convert-models.sh` (see [Build from source](../README.md#build-from-source)).

## Decision models (careful filter steps)

For careful filter steps there are two optional builds of Liquid AI's d1-2B, both in MLX format and downloaded in Settings straight from Liquid AI's repositories, each at one fixed revision and checked file by file:

| In Settings | Exact model | Quantization | Download | Memory while running |
|---|---|---|---|---|
| **Liquid d1-2B (8-bit)** | [`LiquidAI/d1-2B-MLX-8bit`](https://huggingface.co/LiquidAI/d1-2B-MLX-8bit) | 8-bit | about 2.2 GB | about 3.3 GB |
| **Liquid d1-2B (4-bit)** | [`LiquidAI/d1-2B-MLX-4bit`](https://huggingface.co/LiquidAI/d1-2B-MLX-4bit) | 4-bit | about 1.4 GB | about 2.2 GB |

Both run at the same speed and are released from memory when idle. The 8-bit build is the more accurate; the 4-bit build is for Macs with less memory. On 83 test images and 7 questions the two gave the same answer 566 times out of 581, and every difference was an image the 8-bit build was itself unsure about. One of the two is enough. Settings chooses which one careful steps use, and each keeps its own answers.

## Licences

MobileCLIP-S4's weights are published by Apple under its own [research licence](https://huggingface.co/apple/MobileCLIP-S4), not MIT. Liquid d1-2B is published under the [LFM Open License v1.0](https://huggingface.co/LiquidAI/d1-2B/blob/main/LICENSE). See [License](../README.md#license) in the README for the full notes.

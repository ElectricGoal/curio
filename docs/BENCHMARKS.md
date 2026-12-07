# Benchmarks

Numbers from one run, recorded in [`benchmark-results/swift-engine.json`](benchmark-results/swift-engine.json). Treat them as a rough guide: the sample is small and there is one machine.

## Setup

- **Hardware:** Apple M4, macOS 27.0 (2026-11-14).
- **Input:** 84 mixed images (photos, screenshots, icons), one of them undecodable, so 83 indexed; 16 text queries.
- **Scope:** the whole pipeline — decode, resize, embed — through the app's engine (`NativeEngine`: Core ML float16 on the GPU, SQLite index).
- **First use** is the first run with a model, when macOS prepares it for the GPU. **Later launches** reuse that preparation.

## Swift engine (the app)

| Model | Run | Ready after start | Index 83 images | Images/s | Text query | Peak memory |
|---|---|---|---|---|---|---|
| MobileCLIP-S4 | first use | 24.8 s | 27.5 s | 31.1 | 8.2 ms | 0.36 GB |
| MobileCLIP-S4 | later launches | 0.19 s | 2.7 s | 33.0 | 8.0 ms | 0.22 GB |
| CLIP ViT-B/32 | first use | 8.2 s | 9.2 s | 91.2 | 4.4 ms | 0.25 GB |
| CLIP ViT-B/32 | later launches | 0.09 s | 0.95 s | 96.7 | 4.2 ms | 0.18 GB |

"Index" includes loading the model; "Images/s" does not.

## Against the earlier Python backend

The same run measured the embedder of the previous backend (PyTorch on MPS, batches of 8), since removed from this repository.

| Model | Backend | Ready after start | Images/s | Text query | Peak memory |
|---|---|---|---|---|---|
| MobileCLIP-S4 | Swift (later launches) | 0.19 s | 33.0 | 8.0 ms | 0.22 GB |
| MobileCLIP-S4 | Python | 11.0 s | 22.2 | 34.6 ms | 4.29 GB |
| CLIP ViT-B/32 | Swift (later launches) | 0.09 s | 96.7 | 4.2 ms | 0.18 GB |
| CLIP ViT-B/32 | Python | 24.8 s | 117.5 | 10.9 ms | 1.9 GB |

## Agreement with PyTorch (MobileCLIP-S4)

| Comparison | Top-1 agreement | Top-10 overlap | Lowest image cosine |
|---|---|---|---|
| Model only, same pixels (float16, GPU) | 16/16 | 1.0 | 0.9995 |
| End to end | 10/16 | 0.788 | 0.991 (images 64 px or larger) |
| End to end, same transparency handling | 15/16 | 0.925 | — |

The app draws transparent images on white and applies EXIF rotation; the Python code dropped alpha and ignored rotation. Differences are confined to transparent PNGs and icons under 64 px.

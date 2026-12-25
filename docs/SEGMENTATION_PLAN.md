# Segmentation plan: how CometAnalyser can compete

2026-12-23. Speed and accuracy marked **(measured)** were run on this laptop
(i7-13650HX, RTX 4050 6 GB, MATLAB R2026b). All other numbers come from the linked pages.

## 1. Main points

- Your 2026 U-Net is better than the app shows. The step **after** the network makes the masks too small.
- 10 test images of your own paper (99 comets) **(measured)**:

| Result | F1 at IoU 0.5 | Mean IoU per comet |
|---|--:|--:|
| CellProfiler | 0.773 | 0.687 |
| CometAnalyser 2022 masks | 0.834 | 0.632 |
| 2026 U-Net, network output only | **0.828** | **0.740** |
| 2026 U-Net in the app, Otsu (default) | 0.185 | 0.338 |
| 2026 U-Net in the app, Triangle | 0.810 | 0.705 |
| 2026 U-Net in the app, Average | 0.513 | 0.500 |

- Why: the app uses the network mask only as a search area. Then it thresholds each comet again. Otsu keeps only the bright part.
- **Changed 2026-12-25:** when the four comet and head settings (threshold offset, dilation) are all 0, the app now keeps the original U-Net masks. The Otsu / Triangle / Average rows are the old way. You still get it when any of the four is not 0.
- It is not the same on all images. 12 images from your training folders, so these scores are too optimistic **(measured)**:

| F1 at IoU 0.5 | Network only | Otsu | Triangle | Average |
|---|--:|--:|--:|--:|
| Fluorescent | **0.667** | 0.405 | 0.507 | 0.620 |
| Silver | 0.803 | 0.836 | **0.844** | **0.844** |

- So: the network mask is better for fluorescent. For silver both ways are fine.
- Weak point: fluorescent **heads**. The network draws many heads in several pieces, and its head score is lower (pixel IoU 0.39, old way with Otsu 0.48). Better training is the fix.
- Limits: only 10 test images, and one image holds 41 of the 99 comets.

## 2. Competitors

Do not compare these numbers directly with the table above. The images and the scores differ.

| Tool | Method | Published result | Weak point |
|---|---|---|---|
| [COMPASS](https://arxiv.org/pdf/2610.04680) (Oct 2026) | YOLO11x-seg, trained on DeepComet | mask AP 0.593, box AP 0.713 (hard images); new species: precision 0.964, recall 0.899 | no tail mask; head found by a rule; speed not given |
| [DeepComet](https://pmc.ncbi.nlm.nih.gov/articles/PMC7609680/) (2020) | Mask R-CNN, ResNet-50 | mask AP50 0.897, mask AP 0.601 | fluorescent only; head = circle |
| Comet Former (preprint) | U-MixFormer | head IoU 66.2 %, tail 97.6 %, F1 84.7 % | I saw only a search snippet, the page is blocked |
| [OpenComet](https://pmc.ncbi.nlm.nih.gov/articles/PMC3949099) (2014) | classic threshold + shape | box AP50 0.359 (measured by DeepComet) | misses hard comets |
| HiComet | classic | box AP50 0.255 (measured by DeepComet) | same |
| [AutoComet](https://doi.org/10.1016/j.redox.2023.102680) (2023) | classic, no deep learning | under 3 s per comet; no accuracy numbers found | I read only the abstract |
| [CellProfiler](https://pmc.ncbi.nlm.nih.gov/articles/PMC9385450/) | classic pipeline | see section 1 | needs tuning |
| Comet Assay IV | commercial, semi-manual | used as reference by others | paid |

**Why you are invisible:** the others publish AP on the DeepComet test images. CometAnalyser does not.

**Your openings**
- Real pixel masks for head **and** tail. COMPASS and DeepComet do not give these.
- Silver-stained images. I found no public silver benchmark. You could publish the first one.

## 3. Models to use

Your limits: a few seconds on a laptop GPU, 30-40 s on CPU, per image.

| # | For | Model | GPU | CPU | Size |
|---|---|---|--:|--:|--:|
| 1 | **MATLAB, GPU** | U-Net with ResNet-18 encoder | 0.8 s | 6.4 s | 9.0 M |
| 2 | **MATLAB, CPU** | DeepLabv3+ with MobileNetV2 | 1.0 s | 2.6 s | 6.8 M |
| 3 | **Open source, GPU** | [nnU-Net v2](https://github.com/MIC-DKFZ/nnUNet), 2D | not timed | - | auto |
| 4 | **Open source, CPU** | U-Net with EfficientNet-B0 ([smp](https://github.com/qubvel-org/segmentation_models.pytorch)), run with ONNX | - | not timed | encoder 4 M |

Times 1-2 **(measured)**: 1200x1600 image, 512x512 tiles, 50 % overlap, network only, untrained weights.
Speed does not depend on training. **Accuracy of these four on comets is not known yet. It must be trained and tested.**

Why these:

1. **U-Net + ResNet-18.** Encoder already trained on ImageNet, which helps with few images. Also fast enough on CPU, so one model could do both jobs.
2. **DeepLabv3+ MobileNetV2.** Fastest on CPU. Risk: softer borders on small heads.
3. **nnU-Net.** Sets itself up. In a [fair test](https://arxiv.org/abs/2404.09556) such U-Nets still match or beat newer transformer and Mamba models. Apache-2.0 licence. The ["M" preset](https://github.com/MIC-DKFZ/nnUNet/blob/master/documentation/resenc_presets.md) wants 9-11 GB; your GPU has 6 GB, so use the standard 2D plan or lower the memory target. Predict with one fold and no mirroring, else it is slow.
4. **smp U-Net.** MIT licence. [EfficientNet-B0 with ImageNet weights](https://smp.readthedocs.io/en/latest/encoders.html). The ONNX file may be imported into MATLAB, so it could run inside your app (to be tested).

Other MATLAB nets, same test **(measured)**:

| Model | GPU | CPU | Note |
|---|--:|--:|---|
| Your U-Net now (31 M) | 1.3-1.6 s | 35 s | at your CPU limit |
| Small U-Net, 32 filters (7.8 M) | 0.6 s | 8.3 s | needs no extra package |
| Small U-Net, 16 filters (1.9 M) | 0.4 s | 2.7 s | needs no extra package |
| DeepLabv3+ ResNet-18 (20.6 M) | 0.5 s | 5.4 s | |
| DeepLabv3+ ResNet-50 (44 M) | 0.9 s | 7.3 s | |
| U-Net + MobileNetV2 (31.5 M) | 1.4 s | 22 s | slow decoder |
| U-Net + ResNet-50 (107 M) | 2.6 s | 86 s | too slow on CPU |

**Free speed-up:** 25 % overlap instead of 50 % halves the time. F1 stayed the same or better (0.828 to 0.837 on the test images).

**Not advised:** YOLO26 / YOLO11 (fast, but the [licence is AGPL-3.0](https://docs.ultralytics.com/models/yolo26), a problem for your BSD app) and Cellpose-SAM (too heavy for CPU).

## 4. Datasets to download

| Dataset | What | Size | Use | Licence |
|---|---|--:|---|---|
| [DeepComet](https://zenodo.org/records/6395303) | 1037 images (837 train, 200 test), 8271 outlined comets, SYBR Gold | 71 MB | **get first**: training + benchmark | non-commercial (CC-BY-NC-SA) |
| [CometAnalyser sets](https://sourceforge.net/projects/cometanalyser/files/) | 33 fluorescent, 54 silver, 10 test images | 0.7 GB | you have these in `images/` | yours |
| [COMPASS bat / turtle](https://zenodo.org/records/20880511) | new species, no manual masks | 2.1 GB | test on unseen data | **not stated, ask the authors** |
| [HIGLE Arabidopsis](https://zenodo.org/records/23735548) | some plant comet images, no masks | 1.7 GB | optional | CC-BY-4.0 |

- Careful: a model trained on DeepComet may inherit "non-commercial". Ask the authors before you ship it. Safe way: ship a model trained on your data, use DeepComet only for the benchmark.
- No public silver set with masks found, other than yours.

## 5. Your annotation style

You: head **inside** the comet. Others: head | tail, side by side.

- **No information is lost. You do not need to annotate again.**
- Your exported masks (0 background, 127 tail, 255 head) are already side by side.
- To your style: `comet = head OR tail`, head stays.
- To their style: `tail = comet AND NOT head`.
- DeepComet outlines the **whole comet**, like you. The first two points give head centre and radius, so the head is a circle there. Do not mix these circle heads with your drawn heads in training. Use DeepComet for the comet outline only.
- Train with 3 classes as now. Then `comet = head + tail`. In nnU-Net the same is called [region-based training](https://github.com/MIC-DKFZ/nnUNet/blob/master/documentation/region_based_training.md).
- **Compare tools on whole comet and on head. Not on "tail".** The word means a different area in each tool.

## 6. Order of work

1. DONE 2026-12-25: with all settings at 0 the app keeps the network mask.
2. Benchmark script in MATLAB: AP50, AP, F1, comet IoU, head IoU, % DNA in tail against manual.
3. Score the current model on the DeepComet test images.
4. Train model 1 and model 2 on your data. Split by **image**, not by patch: today patches of one image can be in both training and test, so the model's own test score can be too high.
5. Train models 3 and 4 in a **separate** repository (this one stays MATLAB-only).
6. Publish: the scores, a silver benchmark, and seconds per image.

Needs your OK first: ResNet-18 and MobileNetV2 support packages, DeepComet, PyTorch.

## 7. Not checked

- Comet Former page: blocked. AutoComet full text: not reachable.
- Open-source models: not timed, nothing installed.
- DeepComet and COMPASS tables were read by a helper program from the pages. Check them against the papers before you publish.

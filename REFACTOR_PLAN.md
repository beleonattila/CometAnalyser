# REFACTOR_PLAN.md — CometAnalyser

**Status: ANALYSIS ONLY.** Written 2026-11-05. No source file was changed in this session (only this file and
`CLAUDE.md` were added). Nothing was executed in MATLAB; every statement about runtime behaviour is derived
from reading code and is marked *(verify)* where it needs your confirmation. The only tool run was
MISS_HIT 0.9.44 (`mh_metric`, `mh_lint`, `mh_style`).

Hard constraints (see `CLAUDE.md §0`): no `.mlapp` edits by Claude, behaviour/file formats/session
compatibility unchanged, Compiler-visible dynamic calls, no signature changes without call-site lists,
MISS_HIT as the only static feedback.

**Please read §8 (questions) before approving anything — several answers change the plan.**

---

## 0. Summary

* 75 code units (70 `.m` + code of 5 `.mlapp`), 11,548 lines, 198 functions, sum of cyclomatic complexity 1,262.
* One file dominates: `CometAnalyser_GUI_App.mlapp` — 3,604 lines, 72 methods; 728 lines are generated layout
  (`createComponents`, untouchable). Of the remaining 2,604 lines, **877 lines (34 %) are 19 callbacks that all do the
  same thing** (re-segment the selected ROI after a parameter change), copy-pasted with small variations.
* 20 functions have cyclomatic complexity > 15 (max 33); 28 functions are longer than 100 lines. The worst ones
  are not GUI callbacks but logic helpers that mix UI, I/O and algorithms (`predictImageSegmentation`,
  `openImageFolder`, `ClassificationMenu_2Selected`, `HistoTriangleThreshold`, …).
* Business logic is entangled with the `app` handle (14 functions read/write `app.comet_handles` and UI
  components), so almost nothing outside `DATAtoBeExtracted/` and a few image helpers is unit-testable today.
* 6 files plus one local function are dead code, there is one `global`, hard-coded `C:\Projects\…` paths in 2 scripts, 3 copies of the
  threshold-selection logic, 5 copies of the class-lookup logic, and **15 latent bugs** (§3.8) — several make
  menu items fail outright (e.g. `app.UIFigure` does not exist).
* Plan: 13 small stages (S0–S12). S0–S4, S8a, S9 and S11 add support files or touch only `.m` files. Stages **S5, S6, S7, S8b, S10 need you to
  paste code into App Designer** (I will provide exact text; I never edit `.mlapp`). The order puts safety nets
  first, then the highest-value/lowest-risk de-duplication, then the GUI thinning.

---

## 1. Baseline metrics (MISS_HIT 0.9.44)

### 1.1 How it was measured (reproducible)

```bash
pip install miss_hit --break-system-packages
mh_metric --ignore-config --single --text out/metric_repo.txt functions Segmentation DATAtoBeExtracted DATAfunctionsRepository
mh_metric --ignore-config --single --json out/metric_repo.json functions Segmentation DATAtoBeExtracted DATAfunctionsRepository
# .mlapp code was extracted (read-only, CDATA-aware Python) to a scratch directory OUTSIDE the repo, then:
mh_metric --ignore-config --single --json out/metric_mlapp.json <scratch>/mlapp_extract
mh_lint  --ignore-config --brief --single <same dirs>;  mh_style --ignore-config --brief --single <same dirs>
```

Notes: *function length* = physical lines from `function` to `end` **including comments** (≈20 of the lines of
most files are the licence header). `cyc` = cyclomatic complexity. Input encoding is MISS_HIT's default CP1252.
`.mlapp` numbers are for the extracted classdef text, i.e. exactly what App Designer stores.

### 1.2 By group

| Group | Files | Lines | Functions | Max CC | Mean CC | Fns CC>10 | Fns CC>20 | Fns >100 lines | Max fn lines |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| `DATAfunctionsRepository/` | 1 | 36 | 1 | 1 | 1.0 | 0 | 0 | 0 | 36 |
| `DATAtoBeExtracted/` | 26 | 1,545 | 26 | 22 | 3.8 | 1 | 1 | 1 | 260 |
| `Segmentation/` | 14 | 2,125 | 27 | 23 | 6.3 | 5 | 3 | 7 | 351 |
| `functions/` (.m) | 29 | 3,227 | 33 | 33 | 10.9 | 12 | 7 | 15 | 213 |
| `CometAnalyser_GUI_App.mlapp` | 1 | 3,605 | 72 | 32 | 7.2 | 9 | 2 | 4 | 728 |
| `classBrowser.mlapp` | 1 | 408 | 14 | 17 | 3.4 | 1 | 0 | 0 | 75 |
| `classNameInput.mlapp` | 1 | 149 | 7 | 4 | 1.7 | 0 | 0 | 0 | 33 |
| `classificationOptions.mlapp` | 1 | 188 | 7 | 4 | 2.0 | 0 | 0 | 0 | 70 |
| `segmentationOptions.mlapp` | 1 | 265 | 11 | 8 | 3.6 | 0 | 0 | 1 | 102 |
| **Total** | **75** | **11,548** | **198** | 33 | | **28** | | **28** | |

Whole-repo: 20 functions with CC > 15, 28 with CC > 10, 28 longer than 100 lines, 65 longer than 50 lines.
Per-file numbers are in **Appendix A**.

### 1.3 The 10 worst functions

**By cyclomatic complexity**

| # | Function | File | CC | Lines | Nesting | NPath |
|--:|---|---|--:|--:|--:|--:|
| 1 | `predictImageSegmentation` | `functions/predictImageSegmentation.m` | 33 | 204 | 4 | 864,000 |
| 2 | `openImageFolder` | `functions/openImageFolder.m` | 33 | 194 | 5 | 31,364 |
| 3 | `checkString` | `functions/checkString.m` | 33 | 113 | 2 | 6,144 |
| 4 | `ClassificationMenu_2Selected` | main app | 32 | 155 | **10** | 45,130 |
| 5 | `HistoTriangleThreshold` | `functions/HistoTriangleThreshold.m` | 30 | 213 | 4 | 138,240 |
| 6 | `bttnChoiseDialog` | `functions/bttnChoiseDialog.m` | 24 | 206 | 2 | 98,304 |
| 7 | `preprocessPatchDataset` | `Segmentation/preprocessPatchDataset.m` | 23 | 264 | 3 | 13,888 |
| 8 | `MaxDiameterThroughCentroid` | `DATAtoBeExtracted/MaxDiameterThroughCentroid.m` | 22 | 260 | 4 | 60,480 |
| 9 | `autoSegmentClassical` | `Segmentation/autoSegmentClassical.m` | 22 | 239 | 4 | 31,176 |
| 10 | `checkMissingValues4comet_handles` | `functions/checkMissingValues4comet_handles.m` | 22 | 149 | 7 | 9,360 |

(`AddTextToImage` has CC 22 too but is dead code, §3.2.)

**By length**

| # | Function | File | Lines | CC |
|--:|---|---|--:|--:|
| 1 | `createComponents` | main app (generated layout — not refactorable) | 728 | 1 |
| 2 | `trainSemanticSegmentationModelExpert` | `Segmentation/` | 351 | 17 |
| 3 | `trainSemanticSegmentationModel` | `Segmentation/` | 327 | 21 |
| 4 | `preprocessPatchDataset` | `Segmentation/` | 264 | 23 |
| 5 | `MaxDiameterThroughCentroid` | `DATAtoBeExtracted/` | 260 | 22 |
| 6 | `autoSegmentClassical` | `Segmentation/` | 239 | 22 |
| 7 | `HistoTriangleThreshold` | `functions/` | 213 | 30 |
| 8 | `ROI_processing` | `functions/` | 209 | 20 |
| 9 | `bttnChoiseDialog` | `functions/` | 206 | 24 |
| 10 | `predictImageSegmentation` | `functions/` | 204 | 33 |

### 1.4 Worst callbacks in the main app (top 20 by CC, excluding generated `createComponents`)

| Method (callback) | CC | Lines | Nesting | NPath |
|---|--:|--:|--:|--:|
| `ClassificationMenu_2Selected` | 32 | 155 | 10 | 45130 |
| `Menu_Analysis_ExpMeasurements_Callback` | 21 | 170 | 6 | 2597 |
| `figure1WindowButtonMotion` | 19 | 60 | 9 | 50 |
| `TrainNewModelMenuSelected` | 17 | 109 | 3 | 401 |
| `Menu_File_LoadData_Callback` | 17 | 91 | 5 | 440 |
| `TrainClassifierMenuSelected` | 15 | 57 | 3 | 73 |
| `PredictionMenuSelected` | 13 | 69 | 7 | 11 |
| `ClassificationTrainingOptionsMenuSelected` | 13 | 30 | 3 | 6 |
| `figure1WindowButtonDown` | 11 | 36 | 4 | 5 |
| `check_CometFitFreehand_Callback` | 10 | 50 | 3 | 82 |
| `but_CometAdd_Callback` | 10 | 39 | 4 | 30 |
| `slider_comet_Dilation_Callback` | 9 | 54 | 4 | 22 |
| `but_di_less_Callback` | 9 | 50 | 4 | 22 |
| `but_di_plus_Callback` | 9 | 50 | 4 | 22 |
| `text_Dilation_Callback` | 9 | 49 | 4 | 22 |
| `Menu_Analysis_ExpSnapshots_Callback` | 9 | 41 | 4 | 40 |
| `Class_Remove_ButtonPushed` | 9 | 40 | 4 | 14 |
| `SavesegmentationstoUnclassifiedclassMenuSelected` | 9 | 31 | 3 | 14 |
| `MinimumObjectSizeClassicMenuSelected` | 9 | 23 | 2 | 5 |
| `OptionsMenuSelected` | 9 | 22 | 4 | 5 |

### 1.5 Lint and style

| Tool | `.m` files (70) | `.mlapp` code (5) |
|---|---|---|
| `mh_lint` | 42 findings, all `name_value_pairs` (low), all in the two training files (20 + 22) | 0 |
| `mh_style` | **9,034** findings: indentation 5,954 · whitespace_comma 890 · operator_whitespace 553 · naming_parameters 287 · line_length 273 · end_of_statements 182 · unicode 107 · whitespace_assignment 85 · naming_functions 85 · copyright_notice 69 | **2,318**: whitespace_comma 641 · line_length 618 · naming_functions 251 · end_of_statements 211 · operator_whitespace 173 · indentation 156 |

`mh_style` is not a useful gate yet (the style findings are mostly legacy indentation of un-indented function
bodies in the CRLF/Latin-1 files). It is used only on new code until stage S11. `mh_lint` has little
detection power on this code base (e.g. it finds no unused variables), so tests, not lint, carry the safety load.

### 1.6 Proposed targets (goals to track, not predictions)

| Metric | Now | Target after S5–S9 |
|---|--:|--:|
| Main app: non-layout lines | 2,604 | ≤ 1,300 |
| Main app: sum of CC | 522 | ≤ 300 |
| Functions with CC > 15 (whole repo) | 20 | ≤ 6, none in the main app |
| Functions with > 100 lines (excl. `createComponents`) | 27 | ≤ 10 |
| `global` statements | 1 | 0 |
| Copies of threshold-selection logic | 3 | 1 |
| Re-segmentation callbacks (lines) | 19 (877) | 19 (≈ 5 lines each) |

---

## 2. Scope and method

* Read in full: all 70 `.m` files and the code of all 5 `.mlapp` files (via `unzip -p … matlab/document.xml`, CDATA-aware extraction into a scratch
  directory outside the repo). The PDF manual was searched for requirements, the feature-extension workflow and any mention of dead code.
* Cross-reference analysis (who calls whom, who reads/writes which `comet_handles` field, dynamic calls, toolbox usage) was done with scripts over the
  extracted text — heuristic, so treat counts as "about" and re-check before deleting anything.
* Git history context: the last commit before this analysis is *"Fix feval-based feature functions missing from deployed binary"* — the bug class
  that constraint #4 protects against.
* Not done: running anything in MATLAB, inspecting the Compiler project, or reading `appdesigner/appModel.mat` (layout; binary MAT).

## 3. Code smells

### 3.1 Duplication

| What | Copies | Where | Why it matters |
|---|--:|---|---|
| "Re-segment the stored ROI after a parameter change": read state → `segmentComet` (and/or `segmentHead`) → freehand-fit masking → `falseColorsComet` → write `scope` + `MaskComet/MaskHead` | **19 callbacks / 877 lines** (+ identical logic in `ROI_processing` and `addComet`) | `but_th_*`, `but_di_*`, `but_thHead_*`, `but_diHead_*`, `text_*` (reset buttons), `slider_*`, `pop_threshold*`, `check_CometFitFreehand` | Biggest single win. 22 `segmentComet(ROIoriFiltered…)` and 11 `segmentHead(…)` call lines; "To delete external pixels in case of perfect fit" block ×19; `falseColorsComet(ROIori, logical(MaskHead)…` ×19. The copies are **not** identical (guards, bounds, quirks — Appendix B). |
| Slider ↔ value conversions (`/150`, `*150`, `0.5 + x/(255*2)`, `round((v-0.5)*(255*2))`) | ≈ 20 lines | same callbacks | Magic constants (§3.6) |
| "Clear ROI session" 7-line block (`ROIshown=0; ROIori=[]; …; ROI_ULCyx_DRCyx=[]`) | 13 occurrences of `ROIshown = 0` | main app ×10, `createUnclassifiedClassForGreens` ×2, `selecCometFunction` | |
| Guard `~isempty(IndImgShown) && IndImgShown && ~app.calculating && ~SelectACometOngoing` | 15 | main app | |
| Freeze/unfreeze UI: `InterfaceObj=findobj(app.figure1,'Enable','on'); set(…,'Enable','off')` | 5 | main app + `appTextDlg` | |
| Refresh view: `app.axes1.Children.CData = composeImage(app.comet_handles.Imgs_Stretched(:,:,:,app.comet_handles.IndImgShown))` | 13 | main app | |
| Image-number/name label update (`set(app.text_Num…)/set(app.text_Name…)`) | 6 | main app, `createUnclassifiedClassForGreens`, `openImageFolder`, `classBrowser` | |
| Find the class that owns (ImName, cometID): `imFileter & cometIDFilter` loop | 5 (4 files) | `ExpMeasurements`, `figure1WindowButtonMotion`, `clickOnCometSelection`, `ROI_processing`, `removeComet` | Two of the callers guard empty `Members`, the others don't (B11) |
| Classifier `switch Method` (`Tree/KNN/NaiveBayes/ECOC` → `[cLabel, score, cnum]`) | 2 predict + 1 fit | `PredictionMenuSelected`, `ClassificationMenu_2Selected`, `TrainClassifierMenuSelected` | |
| Otsu / Triangle / mean-of-both threshold selection + clamp to [0,255] | 3 | `segmentComet`, `segmentHead`, `autoSegmentClassical` (+ `Triangle` helper call pattern ×6) | `segmentComet` and `segmentHead` are ≈ 85 % identical bodies; differences listed in S4 |
| "Select unannotated images" block + result-message building | 2 (≈ 40 lines each) | `predictImageSegmentation`, `autoSegmentClassical` | |
| Per-object ROI loop incl. write-back (`cometROI(MaskComet>0)=255; …`) and pre-filter `medfilt2 + imgaussfilt` | 2 | `autoSegmentClassical`, `postProcessSegmentation` | |
| `net / netFinal / netAvg` field detection | 2 | `predictImageSegmentation`, `trainSemanticSegmentationModel` | |
| Single-precision TIFF writer (8 `setTag` lines) | 3 | `exportAnnotation`, `oldTrainingDataTransform`, `preprocessPatchDataset/savePatch` | |
| `combinedLoss`, `readPatchImage`, folder validation, class-distribution plot, default augmentation struct | 2–3 each | the two training files, `run_expert_training.m` | **Not identical:** `ceLoss` divides by `max(1,size(Ys,4))` in one file and `size(Ys,4)` in the other |
| `getParam` / `getOption` / `getOpt` (same function, three names) | 3 | `postProcessSegmentation`, `preprocessPatchDataset`, `trainSemanticSegmentationModelExpert` | |
| Intensity un-stretch `Orig = ((Orig-a).*((d-c)/(b-a)))+c;` + 4 line unpacking | 9 of 21 | feature functions | Candidate for a shared helper, but see risk in S4 |
| `Menu_File_OpenS_Callback` vs `Menu_File_OpenF_Callback` | 2 (≈ 22 lines each, differ in one flag) | main app | |
| `but_Left_Callback` vs `but_Right_Callback` | 2 (≈ 36 lines) | main app | |
| First/second perpendicular-diameter blocks and "exact angle else nearest angle" lookups | 2 × 6 | `MaxDiameterThroughCentroid` | |
| 20-line licence/header block | 51 files | everywhere | Noise in every diff; MISS_HIT counts it in function length |

### 3.2 Dead code (no reference found in any `.m` or `.mlapp`)

| Item | Evidence | Proposed action (needs your OK, S2) |
|---|---|---|
| `functions/AddTextToImage.m`, `BitmapFont.m`, `RasterizeText.m` | Only reference each other; GUI uses `insertText` (Computer Vision Toolbox). Third-party (Daniel Warren, Oxford) with no licence file in the repo; `BitmapFont` pops up a figure and contains raw Latin-1 characters | delete |
| `functions/showDataExtracted.m` | Never called; uses deprecated `xlswrite`; moves `LabeledFigures` out of cwd | delete |
| `functions/clearSegmentationFunction.m` | Body is a loop with an empty `if` — has no effect | delete |
| `Segmentation/weightedCrossEntropy.m` | Never referenced | delete |
| `touchesBorder` (local function) in `autoSegmentClassical.m` | Unused; header comment promises "expand ROI × 1.5 and retry", which is not implemented | delete function; leave comment fix to you |
| `ClearAnnotationsMenuSelected` in the main app | Not wired to any component (only its definition exists) | keep until S10 (it is a `.mlapp` edit) |
| `hFigFree2` check in `but_SelectComet_Callback` | Variable never defined in that scope | leave (`.mlapp`) |
| Write-only state: `app.ProjectName`, `app.SegmentationBool`, `comet_handles.ClassID`, `comet_handles.CurrentCometHead_YrowXcol` | Never read | **keep** — fields are part of saved projects |
| `comet_handles.Imgs_Composed` | Only used by the legacy-project migration | keep while legacy migration is supported (Q6) |
| `Segmentation/pixelLabelColorbar.m` | Used, but see B13 | keep |
| `DATAfunctionsRepository/data_TemplateFunction.m` | Template; documented in the user manual | **keep** |

Dead code is also a Compiler-surface question: if your Compiler project lists any of the above as "additional
files" the build breaks after deletion (Q2).

### 3.3 Giant callbacks (main app)

See §1.4. Besides the 19 re-segmentation callbacks (877 lines): `Menu_Analysis_ExpMeasurements_Callback`
(170 lines, CC 21: dialogs + folder checks + per-comet geometry + feature extraction + CSV + labelled figures in
one body), `ClassificationMenu_2Selected` (155 lines, CC 32, nesting 10: dialogs, CSV validation, class
creation, threshold prompt loop, navigation via `but_Right_Callback`, prediction, click-simulation, and a
duplicated 4-way predict switch), `TrainNewModelMenuSelected` (109), `Menu_File_LoadData_Callback` (91, CC 17),
`PredictionMenuSelected` (69), `figure1WindowButtonMotion` (60, CC 19, nesting 9 — hover tooltip with the class lookup).
Callback names are not uniform (`…_Callback`, `…Selected`, `…Pushed`), and three components named `text_*` are buttons.

### 3.4 Global / shared state

* `global progressDLG` in `trainSemanticSegmentationModel.m` — assigned, used and cleared inside that one function;
  can be a local variable.
* The `app` handle is mutated by 14 functions (`comet_handles`, `selectedComet`, `scope`, `axes1`, `pop_class`,
  `text_Num/Name`, `imDatatipText`). `comet_handles` is a 43-field struct that is *both* the data model and the
  UI session state (ROI*, `SelectACometOngoing`, `LoadImagesOngoing`, `h_GUIhelpA` — handles inside a saved struct).
* Sub-apps write straight into the main app (`mainapp.pop_class.Items`, `mainapp.comet_handles.Classes…`,
  `mainApp.selectedComet`, `mainApp.delay`).
* `app.calculating` is a hand-rolled mutex with 89 uses and many early `return`s; `KeyPressFcn 'q'` is its escape hatch.
* `findobj('Tag','window max edit')` (global search of all figures) and `imContrastHandles.Children(1…5)` index into
  `imcontrast` internals.
* `rng(0)` inside `partitionCometData` and `rng(seed)` inside `preprocessPatchDataset` / expert training reset the
  **global** random stream (side effect on the caller).
* Current-folder dependence: `dir('DATAtoBeExtracted')`, `addpath(genpath(pwd))`, `imread('Logo_withCT_BK255.png')`.
* Clock dependence: `datestr(now,30)` for `uniqueIdentifier` and CSV file names; hover throttle uses `now`.
* `CheckpointPath = tempdir` for training.

### 3.5 Hard-coded paths

* `Segmentation/run_expert_training.m`: `C:\Projects\CometAnalyser\SampleImages02_SilverStanined\…` (2 paths) and a
  fixed run folder `run_20260503_235055`; `Segmentation/preprocess_script.m`: same root (plus a commented
  fluorescent variant).
* Relative literals: `'DATAtoBeExtracted'`, `'Logo_withCT_BK255.png'`, `'LabeledFigures'`, `'CometSnapshots'`, `'Images'`,
  `'Masks'`, `'AnalysedDataset.mat'`, `'Autosave_AnalysedDataset.mat'`.
* E-mail addresses embedded in user-facing error strings (`openImageFolder`).
* Stale text: error message in `computeFeatures` refers to the "AnaSP-launcher" (another project).

### 3.6 Magic numbers

| Value | Where | Meaning |
|---|---|---|
| `150` | 10 lines in the main app | max dilation (px); slider scale |
| `255*2`, `0.5` | 10 lines | threshold slider scale: ±255 around 0.5 |
| `25*25` | `reset_Comet_Handles` (`ROIminNumPixels`) | min freehand ROI area |
| `5e-06` (datenum) | `figure1WindowButtonMotion` | hover throttle (≈ 0.43 s) |
| `strel('disk',5)`, `[5 5]` median, `fspecial('average',3)`, `imgaussfilt(…,1)` | `segmentComet/Head`, `ROI_processing`, `autoSegmentClassical`, `postProcessSegmentation` | pre-filter/closing sizes |
| `radiusScaler = 30 / 10`, `log(...)*radiusScaler` | `ROI_processing` | enlarged ROI for re-selected comets |
| `pad = 30` (px) | `postProcessSegmentation` | ROI padding |
| `*1.5`, `*3`, `*0.75`, `majorLen*2` | `autoSegmentClassical` | adaptive ROI factors (comment says "30 %", code says ×2) |
| `100`, `20`, `50000` | `segmentationOptions.minObjectSize/closingRadius`, size dialog bounds | |
| `255` / `127` / `0` | many | predicted-ID / tail / background label values |
| `10:end` | train/predict | 9 metadata columns assumed |
| `1:255` | `addComet`, `classVersionControl` | ID space (max 254 comets / image) |
| `[512 512]`, `10`, `0.5`, `42` | main app preprocessing callback, training | patch size, patches/image, fg probability, seed |
| `0.7 / 0.3`, `1e-4`, `3`, `50`, `0.5` | training | loss weights, L2, warm-up epochs, LR drop period/factor |
| `4`, `240` | `composeClassImage` | catalogue columns, background grey |
| `0.5` | `composeImage` | intensity down-scale in comet regions |

### 3.7 Inconsistent naming

* Mixed styles: `Imgs_Stretched`, `ROIoriFiltered`, `flag_ThresholdMode`, `h_GUIhelpA`, `CometThAddFactor`, `uniqueIdentifier`;
  MISS_HIT reports 85 + 251 `naming_functions` and 287 + 9 `naming_parameters` findings.
* Typos in public identifiers: `selecCometFunction`, `calcLargestInnerTriangleCentorid`, `bttnChoiseDialog`,
  `classifierThershold`, `userThershold`, `FlagNewComets`, `Operation`. **Do not rename public functions** (signature
  rule, saved-project field names, CSV column names). If wanted, add new correctly spelled wrappers later.
* UI components: `text_Threshold` is a push button; `text5…text18` labels; two components share the tag
  `but_diHead_less` (`Class_Remove_Button`, `but_diHead_less`); `Class_Create_Button.Tag = 'CreateNewCLass'`.
* Comments in Italian (`MaxDiameterThroughCentroid`, `showDataExtracted`), template headers "NAME: TemplateFunction"
  in all 21 feature files.

### 3.8 Latent bugs found while reading (NOT to be fixed inside refactor PRs)

Because "behaviour must stay identical", these are catalogued, pinned by tests where feasible, and fixed only
in separate PRs you explicitly approve (Q7). Everything here is by code reading; *none was reproduced*.

| ID | Location | Symptom (by reading) | Confidence |
|---|---|---|---|
| B1 | main app 2052 (`TrainNewModelMenuSelected`), 2795/2808/2822/2830/2835 (`TransformOldTrainingSetMenuSelected`) | `app.UIFigure` does not exist (the figure property is `figure1`) ⇒ "Transform Old Training Set" errors as soon as folders are chosen; "Train New Model" errors when a valid model path is already stored | high |
| B2 | main app 720 (`but_CometRemove_Callback`) | `app.classBrowser_handle.recalcCatalog(app, 0)` passes an extra argument (the sibling call at 682 is `recalcCatalog(0)`) ⇒ error when removing a comet while the Class Browser is open | high |
| B3 | `classBrowser.mlapp` 175–176, 267 | Multi-select branch uses `app.mainApp.ImgsNames` (no such property) and `Members(idx).thumbnailCoor` (field removed by `classVersionControl`); failure path calls `appTextDlg(app,…)` which `classBrowser` does not define | high |
| B4 | main app 2467–2536 (`ClassificationMenu_2Selected`) | In the "measurement file outdated" branch `wb` was never created, then `ishandle(wb)` ⇒ error; ECOC prompt says "≥ 0" but validation demands 0.5–1 | high |
| B5 | main app 2252–2254 | `modelToSave` used as a variable in the error message (undefined there); `isprop` applied to a model object | high |
| B6 | main app 2268, 2272, 2314, 2563 | `questdlg(text,title,{'Yes','No','No'})` is not a valid call form (cell as button); stray `app.calculating` statements echo to the console; "Model saved." shown even when cancelled or no model | high |
| B7 | main app 422–433 (`ExpSnapshots`) | Choosing *Cancel* in "not empty" dialog still creates the folders (the `mkdir` per class runs unconditionally); loop uses `1:ClassCounter` against `numel(classNames)` | medium |
| B8 | `computeFeatures.m` 134–138 | On a feature error: `msgbox` + `return` with a partially filled struct ⇒ later `[TableAll, Tableij]` fails (dissimilar structs) | high |
| B9 | `segmentComet.m` / `segmentHead.m` 47–53 | `nargin<4` branches assign `SeDiskDilation` instead of `SizeDiskDilation` ⇒ calls with < 4 args error; current call sites pass ≥ 4 args | high (latent) |
| B10 | main app 1268, 1282 (`check_CometFitFreehand_Callback`) | `segmentHead` called without `flag_ThresholdHeadMode` (defaults to Otsu) and `falseColorsComet` receives `flag_CometFitFreehand` where siblings pass `flag_CurrentCometType` ⇒ differs from every other re-segmentation callback | high |
| B11 | `ROI_processing.m` 150–153, main app 308–309 | `{Members.ImName}` on a class whose `Members` is `[]` (never populated class) is an error in MATLAB; only `clickOnCometSelection` and `figure1WindowButtonMotion` guard it. `idToShow` may be undefined if no class matches | medium *(verify)* |
| B12 | main app 458–471 (`Menu_File_LoadData_Callback`) | `reset_Comet_Handles` and `resetComponents` run **before** the file dialog; cancelling after answering "Yes" wipes the open project | high (data-loss UX) |
| B13 | `trainSemanticSegmentationModel.m` 290 vs 305 | `pixelLabelColorbar` runs **before** `save(modelName,…)` inside the `try`; it uses `colorbar('peer',gca)` — an undocumented legacy syntax that may error in current releases *(verify)* ⇒ a trained model might not be saved | medium *(verify)* |
| B14 | About dialog (main app 622–653) | Says "v1.4", requirements omit Computer Vision Toolbox and list stale toolbox versions; licence text contains the literal `<copyright holder>` | high |
| B15 | `Menu_Analysis_ExpMeasurements_Callback` | `waitbar(n-1, …)` (value > 1) for the "saving" message; `selectedFolder = dir(selpath)` emptiness test is `size < 3` | low |

### 3.9 Encoding, line endings, headers, UI-in-logic

* Encodings are mixed (33 Latin-1/CP1252, 27 UTF-8, 10 ASCII) and line endings are mixed (39 CRLF, 31 LF).
* Dialogs/waitbars/figures live inside "logic" functions: `computeFeatures` (`msgbox`), `ROI_processing` (`questdlg`),
  `openImageFolder`, `checkMissingValues4comet_handles` (`helpdlg`, `uigetdir`, `listdlg`), `classVersionControl`
  (`waitbar`), `exportAnnotation` (`questdlg`, `helpdlg`, `waitbar`), `predictImageSegmentation`/`autoSegmentClassical`
  (`msgbox`, `waitbar`), `trainSemanticSegmentationModel` (figures, `helpdlg`, `msgbox`+`uiwait`),
  `createUnclassifiedClassForGreens`, `clickOnCometSelection` (`warndlg`). These block headless testing.

---

## 4. Target architecture

```
                 .mlapp callbacks            (thin: read widgets → call adapter → write widgets)
                       │
          functions/ (app-aware adapters; existing names & signatures kept)
                       │  pass arrays / small structs, never `app`
              core/  (NEW: pure, UI-free, no dialogs, no globals, no cwd, no clock)
                       │
        DATAtoBeExtracted/, Segmentation/ algorithms (unchanged public API)
```

Rules for `core/`: no `app` argument; no `msgbox/questdlg/waitbar/figure`; time and randomness injected; returns
values instead of mutating handles; plain function files on the path (Compiler-visible; the folder must be added to
the Compiler project — your action). Proposed units (names/signatures are proposals, to be confirmed per stage):

| Unit (new) | Replaces / used by | Signature sketch |
|---|---|---|
| `core/resegmentRoi.m` | 19 callbacks, `ROI_processing`, `addComet` masking | `[MaskComet, MaskHead, ROIcomposed] = resegmentRoi(ROIori, ROIoriFiltered, ROIsegm, prevMaskHead, p, scope)` with `p` = struct of the 8 parameters, `scope` ∈ `'comet'`,`'head'`,`'both'` |
| `core/cometSliderMap.m` | slider/step arithmetic | convert slider ↔ threshold/dilation, clamp |
| `functions/applyRoiParameter.m` | callbacks | `applyRoiParameter(app, parameter, action)` — the only app-aware piece; ≈ 40 lines |
| `core/findCometClass.m` | 5 copies | `[className, memberIdx, classIdx] = findCometClass(Classes, imName, cometID)` |
| `core/extractMeasurements.m`, `core/writeMeasurementCsv.m` | `Menu_Analysis_ExpMeasurements_Callback` | table + labelled images from arrays; identifier row; CSV |
| `core/featureRegistry.m` | `computeFeatures` lists | single source of the 21 names/handles (§S3) |
| `core/trainCometClassifier.m`, `core/predictCometClasses.m` | 3 switch blocks | model, labels, scores, class index |
| `core/readImageStack.m`, `core/stretchIntensity.m` | `openImageFolder`, `BrightnessContrastMenuSelected` | I/O and maths without dialogs |
| `core/newCometHandles.m`, `core/prepareProjectForSave.m` | `reset_Comet_Handles`, `Menu_File_SaveData_Callback` | same fields, same defaults |
| `core/computeAutoThreshold.m` | 3 copies | mode 0/1/2/3 → threshold in [0,1] |
| `core/selectUnannotatedImages.m`, `core/loadSegmentationModel.m`, `core/writeSingleTiff.m` | segmentation + export code | |

Performance caution: `Imgs_Ori/Imgs_Stretched` are large 4-D `uint8`. Pure functions must receive **slices**
(one image) or read-only references and return slices; returning whole copies of these arrays would double memory
and change timing.

---

## 5. Staged plan

Ordering = value ÷ risk, with safety nets first. Every stage is an independently mergeable PR; stages marked
.mlapp need a *paste-in file* `docs/app_edits/<stage>.md` that you apply in App Designer; I then re-read the `.mlapp`
text (read-only) and diff it against what I shipped. That proves text equality only.

### 5.1 Overview

| Stage | Goal | Value | Risk | `.mlapp` edit by you | You must run in MATLAB |
|---|---|:-:|:-:|:-:|---|
| S0 | CI + MISS_HIT ratchet + repo invariants (no MATLAB code touched) | H | none | no | nothing (check the Compiler project does not glob `tools/ tests/ .github`) |
| S1 | Golden-master + FakeApp harness | H | low | no | tag baseline, run golden generator, run suite twice |
| S2 | Remove dead code | M | low | no | run suite; rebuild binary |
| S3 | Feature registry: one source of truth for the 21 features + consistency guard | H | **med (past bug)** | no | run suite; **rebuild binary and export measurements from the binary** |
| S4 | Pure de-duplication inside existing `.m` files (threshold, class lookup, tiff writer, model loading, …) | H | med | no | run suite (bit-exact) |
| S5 | Thin wrappers for the 19 re-segmentation callbacks | **H** | med | **yes (19 callbacks)** | suite + GUI test + manual checklist |
| S6 | `Export Measurements` → `core/extractMeasurements` | H | med | **yes (1 callback)** | suite + CSV byte-compare + binary smoke |
| S7 | Classification train/predict/classify → `core` + adapter | H | med | **yes (4 callbacks)** | suite + manual |
| S8a | `openImageFolder`, `checkMissingValues…`, `classVersionControl`: logic split from dialogs | M | **med-high (project loading)** | no | suite + load fixtures |
| S8b | `reset_Comet_Handles`, Save/Load, OpenS/OpenF, BrightnessContrast → `core` | M | med | **yes (≈ 6 callbacks)** | suite + manual |
| S9 | Segmentation/DL cleanup (`predictImageSegmentation`, `autoSegmentClassical`, training files, scripts) | M | med | no | suite; run one training epoch manually |
| S10 | Decouple sub-apps from main-app internals | L-M | med | **yes (5 files)** | manual |
| S11 | Style/encoding normalisation, folder by folder | L | med (bytes!) | no | suite + compare |
| S12 | *Optional/decision:* convert main app to programmatic classdef | ? | high, one-way | n/a | — |

Dependencies: S0 → S1 → everything. S2, S3, S4 can run in parallel after S1. S5–S7 need S4. S8a/S9 are `.m`-only and can be done while
you are busy in App Designer. S11 last.

### 5.2 Stage details

#### S0 — Safety net without touching MATLAB code
* **Goal:** regressions in size/complexity and in the dangerous invariants become visible without MATLAB.
* **Files (all new):** `miss_hit.cfg` (root: `project_root`, `tab_width`, `line_length`), per-folder ratchet files
  `functions/miss_hit.cfg` (cyc 33, function_length 213, cnest 7), `Segmentation/miss_hit.cfg` (cyc 23,
  function_length 351, globals 1), `DATAtoBeExtracted/miss_hit.cfg` (cyc 22, function_length 260), a config for the extracted
  `.mlapp` code (cyc 32, function_length 728, cnest 10); `tools/extract_mlapp.py` (CDATA-aware, read-only), `tools/miss_hit_mlapp.cfg`;
  `tools/check_repo_invariants.py`; `.github/workflows/ci.yml` (§7); `.gitignore` += `build/`, `out/`.
  I verified in a scratch copy that `metric "cyc": limit N` in a per-folder `miss_hit.cfg` is honoured and that
  `mh_metric --ci` exits 1 on violation. Ratchet = limits equal today's maxima; tighten after each stage.
* **Invariants checked by `check_repo_invariants.py`:**
  1. `%#function` list = `isdeployed` list = `DATAtoBeExtracted/data_*.m` (I verified equality by script today: 21/21, same order);
  2. no `*.mlapp` changed in a PR unless the PR has the label `mlapp-edit` (enforces constraint #2 against me);
  3. no new `eval/evalin/assignin/str2func/feval(` outside an allow-list (`computeFeatures.m`);
  4. new/changed files under `core/` and `tests/` are ASCII-only, no BOM (stops the encoding mix from growing);
  5. no `DATAtoBeExtracted/data_*.m` file renamed or removed (CSV schema).
* **Risk:** none for runtime. CI could be noisy → ratchet starts at baseline.
* **You test:** nothing in MATLAB. Please tell me whether the Compiler project adds folders recursively
  (then `tools/`, `tests/`, `.github/` would be packaged — I would add the Compiler exclusions in the docs).
* **`.mlapp` edit:** no.

#### S1 — Golden-master harness (executable specification of today's behaviour)
* **Goal:** every later stage compares against outputs produced by the *current* code, generated by you locally.
* **Files (new):** `tests/helpers/FakeApp.m`, `tests/helpers/FakeComponent.m`, `tests/stubs/{questdlg,msgbox,helpdlg,warndlg,waitbar,uigetdir,inputdlg}.m`
  (shadowing stubs, only put on the path by test fixtures), `tests/fixtures/syntheticComet.m` (deterministic comet images),
  `tests/golden/generateGolden.m`, `tests/golden/data/*.mat` (**generated by you**), `tests/unit/Test*.m`, `tests/contract/Test*.m`.
* **Risk:** low — additive. Golden files are only as good as the baseline commit: tag it `pre-refactor-baseline` first.
* **You test:** (1) tag baseline; (2) run `tests/golden/generateGolden.m` in R2026a on the OS you ship from; (3) run
  `runtests('tests')` twice — both must pass on the *unmodified* code (this also proves determinism of the harness);
  (4) commit the `.mat` files (sizes are small if synthetic; real sample images are optional, Q5).
* **`.mlapp` edit:** no.

#### S2 — Remove dead code (on your approval of the list in §3.2)
* **Files:** delete `AddTextToImage.m`, `BitmapFont.m`, `RasterizeText.m`, `showDataExtracted.m`, `clearSegmentationFunction.m`,
  `weightedCrossEntropy.m`; remove `touchesBorder` from `autoSegmentClassical.m`.
* **Risk:** low; only if the Compiler project or external scripts name these files. Nothing in the user manual mentions them (searched the PDF text).
* **You test:** suite; rebuild binary; start it.
* **`.mlapp` edit:** no.

#### S3 — Feature registry (single source of truth; Compiler-visibility guard)
* **Goal:** eliminate the hand-synchronised triple list in `computeFeatures` that caused the earlier "features missing in
  the binary" bug, **without changing output**.
* **Design (proposal):** `core/featureRegistry.m` returns an ordered cell of `{name, @handle}` for the 21 features
  (handles are static references ⇒ visible to the Compiler); `computeFeatures` uses it when `isdeployed`, and keeps the
  `dir('DATAtoBeExtracted')` discovery in source mode so the **documented drop-in extension workflow keeps working**
  (Q8). `%#function` pragmas stay (belt and braces). `check_repo_invariants.py` (S0) plus a MATLAB test assert
  `registry == dir listing == pragmas`. `feval(name, …)` stays for the dir-discovered path.
  `computeFeatures` signature and the error behaviour (including B8) unchanged.
* **Files:** `functions/computeFeatures.m`, new `core/featureRegistry.m`, tests.
* **Risk:** medium *consequence* (silent loss of features in the binary), low *probability* with the guard. Column order must stay `dir()` ASCII order.
* **You test (essential):** suite; then **build the standalone binary and export measurements from it**: the CSV must have 9 + 21 columns
  identical in names and order to the golden CSV. Also source mode: drop a copy of `data_TemplateFunction.m` renamed `data_X.m` into
  `DATAtoBeExtracted/` and confirm a 31st column appears.
* **`.mlapp` edit:** no.

#### S4 — Pure de-duplication inside existing files (no signature changes)
Separate PRs, each verified bit-exact by golden tests:
* **S4a** `core/computeAutoThreshold.m` used by `segmentComet`, `segmentHead`, `autoSegmentClassical`. Differences that must be preserved:
  `segmentComet` has mode 0 (freehand fit) and thresholds `Img(:)`, `segmentHead` thresholds `Img(MaskComet>0)` and has no mode 0;
  `segmentHead`'s last mask multiply is by `MaskComet`, `segmentComet`'s by `ManualSegmBW`; `autoSegmentClassical` has
  no dilation/hole logic of its own; the Triangle `binLocations(BinThresh)/length(binLocations)` expression must be copied literally.
  The `SeDiskDilation` typo (B9) is **kept** in the `nargin<…` branches.
* **S4b** `findCometClass` used inside `ROI_processing`, `clickOnCometSelection`, `removeComet` (not the `.mlapp` copies yet). B11 behaviour: keep the unguarded failure unless you approve a fix.
* **S4c** `writeSingleTiff` (3 copies), `loadSegmentationModel` (2), `selectUnannotatedImages` (+ summary message) (2).
* **S4d** shared `combinedLoss`/`readPatchImage`/folder validation for the two training files — **keep the `ceLoss` divisor difference** (parameter).
* **S4e** (optional) helper for the 9 feature functions' un-stretch: skip unless you want it; feature files are the "plug-in API" users copy from the template, and a helper would add a dependency to every user-written feature.
* **Risk:** medium (numerical identity of masks). **You test:** suite (exact equality on `uint8/logical`), plus `mh_metric` deltas in the PR.
* **`.mlapp` edit:** no.

#### S5 — Thin wrappers for the 19 re-segmentation callbacks (highest value)
* **Goal:** 877 lines → ≈ 100. One adapter, 19 one-liners.
* **Files:** new `core/resegmentRoi.m`, `core/cometSliderMap.m`, `functions/applyRoiParameter.m` (+ a small `functions/refreshRoiSegmentation.m` for the
  dropdown/checkbox callbacks); tests; `docs/app_edits/S5_resegmentation.md`. **Then you** paste into App Designer, e.g.

  ```matlab
  function but_th_plus_Callback(app, event)
      applyRoiParameter(app, 'CometThreshold', 'increment');
  end
  function pop_threshold_Callback(app, event)
      app.comet_handles.flag_ThresholdMode = find(strcmp(app.pop_threshold.Items, app.pop_threshold.Value));
      refreshRoiSegmentation(app, 'both');
  end
  ```
  (illustrative; exact text will be shipped and unverified until you run it).
* **Behaviour that must be preserved** (full table in Appendix B): bounds differ (threshold unbounded, dilation `≥ 0`), head callbacks require
  `flag_CurrentCometType==3`, the slider `else` branch resets the slider to the stored value, `pop_*` callbacks start with `MaskHead=[]` while the others start
  from the stored `MaskHead`, `check_CometFitFreehand` has the quirk B10 (pinned by a test, fixed only if you approve), `text_*` "reset" buttons are buttons.
* **Risk:** medium: 19 slightly different behaviours. Mitigation: table-driven golden tests (initial state → action → resulting `MaskComet/MaskHead/ROI*` state and `scope` image) generated from the current callbacks via a GUI test (S1 extension, needs a display), and `FakeApp` tests for the adapter.
* **You test:** the GUI test (`matlab.uitest`, local only) and the manual checklist: for each of the 19 controls, press/drag it on the same ROI in the old and the new build and compare
  `app.comet_handles.MaskComet/MaskHead` (a debug script will do it); check hover/freeze behaviour unchanged.
* **`.mlapp` edit:** **YES — 19 callbacks** (≈ 5 lines each). No new app methods are needed.

#### S6 — `Export Measurements`
* **Goal:** `Menu_Analysis_ExpMeasurements_Callback` 170 lines/CC 21/nesting 6 → ≈ 35 lines (dialogs, waitbar, folder checks stay; geometry, zero-padding,
  `computeFeatures` loop, identifier row, CSV, labelled figures move to `core`).
* **Files:** `core/extractMeasurements.m`, `core/writeMeasurementCsv.m`; clock injected (`uniqueIdentifier` and file-name timestamp come from the adapter); paste-in doc.
* **Preserve:** zero-pad size `max(h,w)+2`, `j` (per-image counter) passed as `Cellj`, `selectedName = '#Error'`, column order, identifier row (`ImageName='Measurement Identifier:'`, `CometID=uniqueIdentifier`, rest NaN), `LabeledFigures` content (`insertText`, FontSize 32), the `exist('TableAll','var')` growth pattern's output, B11/B8/B15 behaviours.
* **Risk:** medium. **You test:** byte-compare CSV (after normalising the timestamp) and image-compare `LabeledFigures` on the same OS; export from the compiled binary.
* **`.mlapp` edit:** **YES — 1 callback.**

#### S7 — Classification
* **Goal:** `ClassificationMenu_2Selected` (CC 32, nesting 10), `PredictionMenuSelected`, `TrainClassifierMenuSelected`, `ClassificationTrainingOptionsMenuSelected` → thin.
* **Files:** `core/trainCometClassifier.m`, `core/predictCometClasses.m`, `functions/classifyUnclassifiedComets.m` (the part that clicks/adds comets needs `app`); paste-in doc.
* **Preserve:** `X = columns 10:end`, `ModelParameters.Method` dispatch, `OptimizeHyperparameters='auto'` options, threshold semantics (B4), `uniqueIdentifier` check. Do not "fix" B4–B6 here.
* **Risk:** medium; Bayesian optimisation is non-deterministic ⇒ tests fix hyper-parameters (no optimisation) for the golden predict path; optimisation path gets a smoke test only.
* **You test:** train→export→load→predict with a small project; compare predictions with the old build on the same CSV and classifier.
* **`.mlapp` edit:** **YES — 4 callbacks.**

#### S8 — Loading, project I/O (highest compatibility risk)
* **S8a (`.m` only):** `openImageFolder` (CC 33): split into `core/readImageStack` + `core/stretchIntensity` + UI shell, signature `bool = openImageFolder(app)` unchanged;
  `checkMissingValues4comet_handles`, `classVersionControl`: logic vs dialog separation, signatures unchanged. Preserve silver-stained double `imcomplement`, channel-choice semantics, error text branches.
* **S8b (`.mlapp`):** `reset_Comet_Handles` → `core/newCometHandles` (same field names, defaults, order), `Menu_File_SaveData_Callback` → `core/prepareProjectForSave`, `Menu_File_Open{S,F}_Callback` merged helper, `BrightnessContrastMenuSelected` stretch via `core/stretchIntensity`.
  **Do not bump `app.version`.** B12 stays.
* **Risk:** med-high — must load projects produced by the current version and by legacy versions. **You provide fixtures:** a v1.01 project saved by the current app (with classes, ID-255 objects and an `Unclassified` class), and (if you still support them) a pre-v1.0 project with `Imgs_Composed` (Q6).
* **You test:** load every fixture in old and new build and compare `comet_handles` fields (`isequaln`) after load; save→load round trip.

#### S9 — Segmentation / deep-learning pipeline
* `predictImageSegmentation` (CC 33, NPath 864,000): split into model-load / environment / loop; share the image-selection and message code (S4c). `autoSegmentClassical` + `postProcessSegmentation`: one per-object ROI routine.
  `trainSemanticSegmentationModel`: drop `global progressDLG`, extract dataset validation, keep `save` ordering (B13 documented). `run_expert_training.m` / `preprocess_script.m`: paths become inputs (`mfilename('fullpath')`-relative defaults), no behaviour change when run with the old values.
* **Preserve:** stride = patch/2, replicate padding, class order Head/Tail/Background, IDs 255/127/0, `rng` seeds and call order (the `rng(...)` side effects are *behaviour*), `Plots='none'` when deployed.
* **Risk:** medium. **Tests:** stub `dlnetwork` (single conv, fixed weights) fixture for `semanticsegPatch` and `predictImageSegmentation`; training is a **manual** smoke (one epoch, tiny dataset).
* **`.mlapp` edit:** no (the main app calls `predictImageSegmentation(app,'single'|'multi')`, `trainSemanticSegmentationModel(patchPath, model, out, opts)`, `autoSegmentClassical(app, …)` with unchanged signatures).

#### S10 — Sub-app decoupling (optional, lower value)
Replace direct writes into `mainApp.*` by a few explicit public methods (`addClass`, `renameClass`, `classNames`, `setSegmentationOptions`) and fix B3 only if approved; touches all five `.mlapp`. Do only if S5–S9 went well.

#### S11 — Style, encoding, headers
Per-folder PRs using `mh_style --fix` restricted to whitespace rules; a script verifies that file *encoding and EOL are unchanged* and that `mh_metric` numbers are unchanged. No logic changes in the same PR. Optionally collapse the 20-line licence headers into a short SPDX-style line (your call; legal text).

#### S12 — Programmatic conversion (decision, not recommended by default)
App Designer can export the app to a plain classdef `.m`, which would enable full diff/lint/CI of the GUI, but it is a one-way door (no more visual editing, `appdesigner/appModel.mat` abandoned). Only worth it if the thin-wrapper approach stalls. Not planned.

### 5.3 Definition of done for every PR
1. MISS_HIT before/after table (template in Appendix C) — no metric worse; ratchet lowered where improved.
2. Changed public names/signatures listed with every call site (including `.mlapp` call sites from `CLAUDE.md §2`) — normally "none".
3. The statement of what was **not** verified (everything that needs MATLAB) and the exact commands/steps you must run.
4. For `.mlapp` stages: the paste-in file, the list of callbacks it replaces, and after you applied it a read-only diff of the extracted text.

---

## 6. Test strategy

### 6.1 Layers

| Layer | Needs MATLAB | Runs in CI | Content |
|---|:-:|:-:|---|
| L0 static | no | yes (Ubuntu) | MISS_HIT ratchet on `.m` + extracted `.mlapp`; invariants script (registry sync, no `.mlapp` edits, banned constructs, ASCII for new files) |
| L1 unit/golden | yes | yes | pure functions vs. golden outputs (`matlab.unittest`) |
| L2 contract | yes | yes | file formats: CSV schema, project `.mat` fixture loads into `comet_handles` with expected fields, classifier/model `.mat` fields, annotation export folder structure |
| L3 adapter (`FakeApp`) | yes | yes (if invisible figures work on the runner *(verify)*) | `addComet`, `removeComet`, `ROI_processing`, `clickOnCometSelection`, `autoSegmentClassical`, `predictImageSegmentation`, `exportAnnotation`, `createUnclassifiedClassForGreens` on a fake app |
| L4 GUI | yes + display | **no (local only)** | `matlab.uitest.TestCase` driving the real app (press buttons/sliders), compiled-binary smoke checklist |

### 6.2 Golden data: how you generate it
1. `git tag pre-refactor-baseline` on the commit you trust (before S2).
2. `tests/golden/generateGolden.m` (I write it in S1; you run it in R2026a on your shipping OS). For every unit it stores `inputs`, `expected`, and `meta` (MATLAB release, OS, git SHA, rng seed, toolbox versions) in `tests/golden/data/<unit>.mat`.
3. Inputs: a deterministic **synthetic comet generator** (Gaussian head + exponential tail, rotation, seeded noise; fluorescent and inverted "silver" variants; with-head / without-head / empty-mask cases) so the repo stays small and data is shareable, plus (optional) a few real crops you provide (Q5).
4. Coverage priority (risk-ordered): the 21 feature functions × {head, no head, empty, odd intensity range} and `computeFeatures` whole table; `segmentComet`/`segmentHead` × modes 0–3 × additive factors {−20,0,20} × dilations {0,3}; `HistoTriangleThreshold` × versions {0,1,10,11}; `falseColorsComet`, `composeImage`, `composeClassImage`, `classFilteredImage`; `calcLargestInnerTriangleCentorid`; `checkFluorescentImages`; `oldComposed2NewStretched`; `postProcessSegmentation`; FakeApp sequences (`add → remove → clear`) with full state equality; `exportAnnotation` output files; the measurement CSV; project-load fixtures.
5. Tolerances: `logical/uint8/int/char/table(string)` exact; `double` `RelTol 1e-10, AbsTol 1e-12`; DL outputs `AbsTol 1e-5`. If Windows-generated goldens differ on the Linux runner beyond these tolerances the unit gets tag `platform` and runs on Windows CI only (Q11).
6. Non-determinism handled explicitly: `rng` seeded inside tests; `now/datestr` replaced by injected values in new code and compared after normalisation in old-code goldens; Bayesian optimisation excluded from goldens.

### 6.3 `FakeApp` sketch (for L3)
`classdef FakeApp < handle` with the properties the functions touch (`comet_handles`, `selectedComet`, `CometIcon`, `imDatatipText`, `classBrowser_handle`, `calculating`) and components as `matlab.mixin.SetGet` objects so that `set(app.text_Num,'Text',…)`, `app.pop_class.Items`, `app.scope.ImageSource` work; `axes1` is a real axes in an invisible figure (functions do `imshow(…,'Parent',app.axes1)` and `app.axes1.Children.CData = …`);
`appTextDlg` records messages instead of blocking (`waitfor`). Dialog functions are shadowed by `tests/stubs/*.m` through a `PathFixture` so no test can hang. Whether invisible figures behave on a headless Linux runner must be confirmed in CI *(verify)*.

### 6.4 What stays manual (checklist to be written in S1)
Freehand selection (`drawfreehand`), hover tooltips, window-button handlers, `imcontrast` dialog, sub-app dialogs, class browser selection, autosave prompt, `q` key unlock, deployed-vs-source differences (`isdeployed` branches), GPU path, a full train/fine-tune run.

---

## 7. CI (GitHub Actions) — to be committed in S0/S1, not now

```yaml
name: ci
on:
  pull_request:
  push:
    branches: [main]

jobs:
  static:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }
      - uses: actions/setup-python@v5
        with: { python-version: '3.12' }
      - run: pip install miss_hit==0.9.44
      - name: Invariants (registry sync, banned constructs, new-file encoding)
        run: python3 -I tools/check_repo_invariants.py
      - name: Guard — .mlapp may only change in PRs labelled mlapp-edit
        if: github.event_name == 'pull_request' && !contains(github.event.pull_request.labels.*.name, 'mlapp-edit')
        run: |
          if git diff --name-only origin/${{ github.base_ref }}...HEAD | grep -E '\.mlapp$'; then
            echo "A .mlapp file changed without the 'mlapp-edit' label"; exit 1; fi
      - name: Extract .mlapp code (read-only copies)
        run: |
          mkdir -p build/mlapp_extract
          for f in CometAnalyser_GUI_App.mlapp functions/*.mlapp; do python3 -I tools/extract_mlapp.py "$f" build/mlapp_extract; done
          cp tools/miss_hit_mlapp.cfg build/mlapp_extract/miss_hit.cfg
      - name: MISS_HIT metric ratchet
        run: mh_metric --ci functions Segmentation DATAtoBeExtracted DATAfunctionsRepository core build/mlapp_extract
      - name: MISS_HIT lint
        run: mh_lint --brief functions Segmentation DATAtoBeExtracted DATAfunctionsRepository core
      - name: MISS_HIT style (new code only until S11)
        run: mh_style --brief core tests

  matlab:
    runs-on: ubuntu-latest        # or windows-latest if goldens are platform-specific (Q11)
    needs: static
    steps:
      - uses: actions/checkout@v4
      - uses: matlab-actions/setup-matlab@v2
        with:
          release: R2026a          # <- confirm (Q1)
          products: >
            Image_Processing_Toolbox
            Computer_Vision_Toolbox
            Deep_Learning_Toolbox
            Statistics_and_Machine_Learning_Toolbox
      - uses: matlab-actions/run-tests@v2
        with:
          source-folder: functions;Segmentation;DATAtoBeExtracted;core
          select-by-folder: tests/unit;tests/contract;tests/adapter
          test-results-junit: build/test-results/results.xml
          code-coverage-cobertura: build/coverage/coverage.xml
      - uses: actions/upload-artifact@v4
        if: always()
        with: { name: matlab-results, path: build }
```

Paths that do not exist yet (`core`, `tests`) are added to the commands by the stage that creates them.

Caveats *(verify against the current marketplace documentation — I could not check them from here)*: major versions of
`matlab-actions/*` and the exact input names; whether the release `R2026a` and the product names are available;
licensing — as I understand it MathWorks provides no-cost hosted MATLAB for **public** repositories, while private repositories need a
MathWorks batch-licensing token (Q4). GUI tests (L4) and compilation cannot run in CI; the binary build and smoke test remain a local release step.

---

## 8. Questions that change the plan

1. **MATLAB release.** Is **R2026a** (what the `.mlapp` metadata says) the only release you develop and compile with? Which release do your users' standalone installers use (MATLAB Runtime version)? Do you need source-mode support for anything older than R2026a (the manual still says R2021a)? (Affects `unet`/`trainnet`/schedule-object assumptions, CI `release:`.)
2. **Compiler project.** `*.prj` is git-ignored. Can you paste its settings or commit it? I need: entry-point file, **additional files** (is `Logo_withCT_BK255.png` listed? `Icon.png`?), whether folders are added recursively (so `tools/`, `tests/`, `core/` would be packaged), packaged toolboxes, and for which platforms you build (the manual mentions Windows, macOS ARM and Linux standalone versions).
3. **Toolboxes.** Please confirm the licensed set; in particular that **Computer Vision Toolbox** is required (used by `insertText`, `insertObjectAnnotation`, `pixelLabelDatastore`, `unet`) and that the About dialog/manual should say so (B14 — text-only fix, `.mlapp`). Is Parallel Computing Toolbox/GPU expected in the standalone builds?
4. **Repository visibility / CI licence.** Is `beleonattila/cometanalyser` public? (Hosted MATLAB in GitHub Actions is straightforward for public repos; private repos need a batch-licensing token.) Do you want CI on Linux, Windows, or both?
5. **Sample data.** Can you provide (and may it live in the repo, Git LFS or a release asset?) 3–5 anonymised images each of fluorescent and silver-stained comets, a project `.mat` saved by the current version (with classes, an `Unclassified` class and ID-255 objects), an exported measurement CSV, a classifier `.mat`, and a small segmentation model `.mat`? Synthetic data covers the maths but not real-world edge cases.
6. **Backward compatibility — what must stay loadable?** (a) projects with `version 1.01`; (b) pre-1.0 projects with `Imgs_Composed` (keep `classVersionControl` path?); (c) old CSV schemas; (d) classifier `.mat` (`modelToSave`) from old versions; (e) segmentation models without `classNames/patchSize` (already rejected today); (f) PNG training sets (pre-v1.3).
7. **Latent bugs (§3.8).** "Behaviour identical" means B1–B15 keep failing. Options: (A) preserve all, fix later in separate PRs; (B) fix the unambiguous crashes (B1, B2, B4, B5, B6, B8, B9) in a dedicated PR before S5, since they only turn errors into working behaviour; (C) fix none. Which? In particular B10 (check_CometFitFreehand differs from its siblings) and B12 (load wipes the project before the dialog) change observable behaviour.
8. **Feature plug-in mechanism.** Keep the documented source-mode drop-in (`dir('DATAtoBeExtracted/data_*.m')`) and use the registry only for the binary (proposal)? Or move fully to an explicit registry (adding a feature then needs a registry edit and a rebuild, in source mode too)?
9. **Dead code deletion (§3.2).** OK to delete the 6 files and `touchesBorder`? Any scripts, notebooks or collaborators' code outside this repo that call `showDataExtracted`, `weightedCrossEntropy`, or the Oxford text helpers?
10. **`core/` folder and naming.** Is a new top-level `core/` (flat, no `+package`) acceptable for the Compiler project and your habits? Should I add correctly-spelled wrappers for typo'd public names, or never touch them?
11. **Cross-platform goldens.** Do you develop on Windows and want CI on Linux? Are you willing to generate goldens on both if numerics differ at tolerance level?
12. **Training scripts.** Are `run_expert_training.m`/`preprocess_script.m` run on HPC/Linux by you or collaborators? (Their paths are Windows-only today; S9 would parameterise them.)
13. **App Designer availability.** Are you comfortable applying 19 + ~10 callback pastes (S5–S8b)? If not, we can stop after S4 and S9 (`.m`-only) and still get most of the metric improvement outside the GUI file.
14. **Programmatic conversion (S12).** Do you ever want the GUI as plain `.m`? (Default: no.)
15. **Style/encoding policy.** Should new files be ASCII + LF while old files stay untouched until S11? Do you want licence headers kept as is in every file?

---

## Appendix A — per-file MISS_HIT baseline (75 code units)

Columns: lines (file), number of functions, max cyclomatic complexity, sum of CC, longest function (lines), max nesting.

| File | Lines | Fns | Max CC | Sum CC | Longest fn (lines) | Max nesting |
|---|--:|--:|--:|--:|--:|--:|
| `[mlapp] classBrowser.mlapp` | 408 | 14 | 17 | 47 | 75 | 6 |
| `[mlapp] classificationOptions.mlapp` | 188 | 7 | 4 | 14 | 70 | 1 |
| `[mlapp] classNameInput.mlapp` | 149 | 7 | 4 | 12 | 33 | 3 |
| `[mlapp] CometAnalyser_GUI_App.mlapp` | 3605 | 72 | 32 | 522 | 728 | 10 |
| `[mlapp] segmentationOptions.mlapp` | 265 | 11 | 8 | 40 | 102 | 1 |
| `DATAfunctionsRepository/data_TemplateFunction.m` | 36 | 1 | 1 | 1 | 36 | 0 |
| `DATAtoBeExtracted/AngleBetweenTwoPoints.m` | 70 | 1 | 2 | 2 | 70 | 1 |
| `DATAtoBeExtracted/AngleBetweenTwoVectors.m` | 63 | 1 | 2 | 2 | 63 | 1 |
| `DATAtoBeExtracted/ComputeMaskMaxTailj.m` | 76 | 1 | 4 | 4 | 76 | 1 |
| `DATAtoBeExtracted/data_Comet_Area_inPixels.m` | 42 | 1 | 2 | 2 | 42 | 1 |
| `DATAtoBeExtracted/data_Comet_Max_Length_inPixels.m` | 48 | 1 | 2 | 2 | 48 | 1 |
| `DATAtoBeExtracted/data_Comet_Mean_Intensity.m` | 50 | 1 | 3 | 3 | 50 | 1 |
| `DATAtoBeExtracted/data_Comet_Sphericity.m` | 51 | 1 | 3 | 3 | 51 | 2 |
| `DATAtoBeExtracted/data_Comet_Std_Intensity.m` | 50 | 1 | 3 | 3 | 50 | 1 |
| `DATAtoBeExtracted/data_Comet_Sum_Intensities.m` | 50 | 1 | 3 | 3 | 50 | 1 |
| `DATAtoBeExtracted/data_Head_Area_inPixels.m` | 42 | 1 | 2 | 2 | 42 | 1 |
| `DATAtoBeExtracted/data_Head_Max_Length_inPixels.m` | 48 | 1 | 2 | 2 | 48 | 1 |
| `DATAtoBeExtracted/data_Head_Mean_Intensity.m` | 50 | 1 | 3 | 3 | 50 | 1 |
| `DATAtoBeExtracted/data_Head_PercentDNA.m` | 42 | 1 | 4 | 4 | 42 | 1 |
| `DATAtoBeExtracted/data_Head_Sphericity.m` | 51 | 1 | 3 | 3 | 51 | 2 |
| `DATAtoBeExtracted/data_Head_Std_Intensity.m` | 50 | 1 | 3 | 3 | 50 | 1 |
| `DATAtoBeExtracted/data_Head_Sum_Intensities.m` | 50 | 1 | 3 | 3 | 50 | 1 |
| `DATAtoBeExtracted/data_Tail_Area_inPixels.m` | 44 | 1 | 2 | 2 | 44 | 1 |
| `DATAtoBeExtracted/data_Tail_Extent_Moment.m` | 42 | 1 | 4 | 4 | 42 | 1 |
| `DATAtoBeExtracted/data_Tail_Length_Max_Direction_Line_inPixels.m` | 57 | 1 | 5 | 5 | 57 | 3 |
| `DATAtoBeExtracted/data_Tail_Mean_Intensity.m` | 51 | 1 | 3 | 3 | 51 | 1 |
| `DATAtoBeExtracted/data_Tail_Olive_Moment.m` | 55 | 1 | 5 | 5 | 55 | 1 |
| `DATAtoBeExtracted/data_Tail_PercentDNA.m` | 42 | 1 | 4 | 4 | 42 | 1 |
| `DATAtoBeExtracted/data_Tail_Std_Intensity.m` | 51 | 1 | 3 | 3 | 51 | 1 |
| `DATAtoBeExtracted/data_Tail_Sum_Intensities.m` | 51 | 1 | 4 | 4 | 51 | 1 |
| `DATAtoBeExtracted/MaxDiameterThroughCentroid.m` | 260 | 1 | 22 | 22 | 260 | 4 |
| `DATAtoBeExtracted/rotateAround.m` | 59 | 1 | 2 | 2 | 59 | 1 |
| `functions/addComet.m` | 112 | 1 | 12 | 12 | 112 | 2 |
| `functions/AddTextToImage.m` | 98 | 1 | 22 | 22 | 98 | 2 |
| `functions/BitmapFont.m` | 79 | 1 | 6 | 6 | 79 | 1 |
| `functions/bttnChoiseDialog.m` | 206 | 2 | 24 | 25 | 206 | 2 |
| `functions/calcLargestInnerTriangleCentorid.m` | 54 | 1 | 1 | 1 | 54 | 0 |
| `functions/checkFluorescentImages.m` | 59 | 1 | 2 | 2 | 59 | 1 |
| `functions/checkMissingValues4comet_handles.m` | 149 | 1 | 22 | 22 | 149 | 7 |
| `functions/checkString.m` | 113 | 1 | 33 | 33 | 113 | 2 |
| `functions/classFilteredImage.m` | 58 | 1 | 2 | 2 | 58 | 1 |
| `functions/classVersionControl.m` | 74 | 1 | 7 | 7 | 74 | 3 |
| `functions/clearAnnotationFunction.m` | 48 | 1 | 4 | 4 | 48 | 3 |
| `functions/clearSegmentationFunction.m` | 40 | 1 | 3 | 3 | 40 | 2 |
| `functions/clickOnCometSelection.m` | 105 | 1 | 9 | 9 | 105 | 4 |
| `functions/composeClassImage.m` | 113 | 1 | 8 | 8 | 113 | 4 |
| `functions/composeImage.m` | 77 | 1 | 1 | 1 | 77 | 0 |
| `functions/computeFeatures.m` | 140 | 1 | 7 | 7 | 140 | 3 |
| `functions/createUnclassifiedClassForGreens.m` | 91 | 1 | 6 | 6 | 91 | 4 |
| `functions/falseColorsComet.m` | 62 | 1 | 4 | 4 | 62 | 1 |
| `functions/HistoTriangleThreshold.m` | 213 | 1 | 30 | 30 | 213 | 4 |
| `functions/oldComposed2NewStretched.m` | 48 | 1 | 1 | 1 | 48 | 0 |
| `functions/openImageFolder.m` | 194 | 1 | 33 | 33 | 194 | 5 |
| `functions/predictImageSegmentation.m` | 204 | 1 | 33 | 33 | 204 | 4 |
| `functions/RasterizeText.m` | 79 | 1 | 10 | 10 | 79 | 2 |
| `functions/removeComet.m` | 84 | 1 | 8 | 8 | 84 | 4 |
| `functions/ROI_processing.m` | 209 | 1 | 20 | 20 | 209 | 4 |
| `functions/segmentComet.m` | 136 | 1 | 14 | 14 | 136 | 1 |
| `functions/segmentHead.m` | 132 | 1 | 13 | 13 | 132 | 1 |
| `functions/selecCometFunction.m` | 112 | 1 | 11 | 11 | 112 | 5 |
| `functions/showDataExtracted.m` | 138 | 4 | 5 | 12 | 138 | 2 |
| `Segmentation/augmentCometImage.m` | 124 | 1 | 16 | 16 | 124 | 2 |
| `Segmentation/autoSegmentClassical.m` | 248 | 2 | 22 | 26 | 239 | 4 |
| `Segmentation/exportAnnotation.m` | 118 | 1 | 9 | 9 | 118 | 2 |
| `Segmentation/oldTrainingDataTransform.m` | 52 | 1 | 5 | 5 | 52 | 2 |
| `Segmentation/partitionCometData.m` | 82 | 1 | 1 | 1 | 82 | 0 |
| `Segmentation/pixelLabelColorbar.m` | 47 | 1 | 1 | 1 | 47 | 0 |
| `Segmentation/postProcessSegmentation.m` | 142 | 2 | 9 | 12 | 133 | 2 |
| `Segmentation/preprocess_script.m` | 11 | 1 | 1 | 1 | 11 | 0 |
| `Segmentation/preprocessPatchDataset.m` | 297 | 3 | 23 | 26 | 264 | 3 |
| `Segmentation/run_expert_training.m` | 62 | 1 | 3 | 3 | 62 | 1 |
| `Segmentation/semanticsegPatch.m` | 81 | 1 | 6 | 6 | 81 | 3 |
| `Segmentation/trainSemanticSegmentationModel.m` | 363 | 3 | 21 | 25 | 327 | 2 |
| `Segmentation/trainSemanticSegmentationModelExpert.m` | 482 | 8 | 17 | 37 | 351 | 3 |
| `Segmentation/weightedCrossEntropy.m` | 16 | 1 | 1 | 1 | 16 | 0 |
| **Total (75 files)** | **11548** | **198** | | **1262** | | |

## Appendix B — the 19 re-segmentation callbacks: behaviour to preserve (from reading, unverified)

Common state read: `ROIshown`, `flag_CurrentCometType` (1 without tail, 2 without head, 3 with tail and head), `ROIori`, `ROIoriFiltered`,
`ROIsegm`, `flag_CometFitFreehand`, `MaskComet`, `MaskHead`, thresholds/dilations/modes. Common tail: apply freehand-fit masking
(`Mask*(ROIsegm==0)=0` when `flag_CometFitFreehand==1`), `scope.ImageSource = uint8(falseColorsComet(ROIori, logical(MaskHead), logical(MaskComet), type))`, store masks.
In freehand mode the comet is segmented with `segmentComet(ROIoriFiltered, ROIsegm, 0, 0, 0)`.

| Callback | Guard | Parameter change | Recomputes | Remarks |
|---|---|---|---|---|
| `but_th_less/plus` | `ROIshown==1`, type non-empty | `CometThAddFactor ∓ 1` (**no bounds**); text; slider = `0.5 + x/(255*2)` | comet; `MaskHead=MaskComet` if type 1, else head = stored `MaskHead` | |
| `but_di_less/plus` | same | `CometSizeDiskDilation ∓ 1`, applied only if result `≥ 0`; slider = `x/150` (no upper bound) | comet (as above) | |
| `but_thHead_less/plus` | `ROIshown==1`, type == 3 | `HeadThAddFactor ∓ 1` (no bounds) | head only: `segmentHead(ROIoriFiltered, MaskComet, HeadTh, HeadDil, flag_ThresholdHeadMode)` | comet mask kept |
| `but_diHead_less/plus` | type == 3 | `HeadSizeDiskDilation ∓ 1`, only if `≥ 0` | head only | |
| `text_Threshold`, `text_Dilation` | as comet buttons | reset to 0 | comet | these are buttons |
| `text_ThresholdHead`, `text_DilationHead` | type == 3 | reset to 0 | head only | |
| `slider_comet_threshold` | `ROIshown==1`, type non-empty; **else** slider is reset to stored value | `round((v−0.5)*(255*2))` | comet | |
| `slider_comet_Dilation` | same (+ `≥ 0` inner check) | `round(v*150)` | comet | |
| `slider_head_threshold`, `slider_head_Dilation` | type == 3; else slider reset | analogous | head only | |
| `pop_threshold` | always sets `flag_ThresholdMode = find(Items==Value)`; recompute only if `ROIshown==1` | mode | both: starts with `MaskHead=[]`; type 1 → head = comet; type 3 → `segmentHead(…, flag_ThresholdHeadMode)` | type 2 leaves `MaskHead=[]` |
| `pop_thresholdHead` | same with `flag_ThresholdHeadMode` | mode | both (same as above) | |
| `check_CometFitFreehand` | if `SelectACometOngoing==1` or `LoadImagesOngoing==1`: restore checkbox and return | `flag_CometFitFreehand = Value` | both | **B10:** `segmentHead` without head-mode argument and `falseColorsComet(…, flag_CometFitFreehand)` |

## Appendix C — PR report template

```
### MISS_HIT (before → after)
| Metric | Before | After |
|---|--:|--:|
| Files / lines | | |
| Max CC / sum CC | | |
| Functions CC>15 / >10 | | |
| Functions >100 lines / longest | | |
| mh_lint findings | | |
| mh_style findings (changed files) | | |
### Public API
Changed names/signatures: none | <list with every call site>
### Not verified here (needs MATLAB)
- <exact steps>
```

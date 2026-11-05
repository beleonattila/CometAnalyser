# CLAUDE.md — CometAnalyser

Guidance for Claude Code sessions working on this repository. Written from a read-only
analysis session on 2026-11-05 (no code was changed). Everything below was derived by
reading the sources and running MISS_HIT; **nothing here has been executed in MATLAB.**
Statements marked *(verify)* are inferences the maintainer must confirm locally.

---

## 0. HARD CONSTRAINTS (verbatim — these override everything else)

- There is NO MATLAB in this environment. You cannot run or test MATLAB code. Never
  claim something works; state what I must verify locally.
- NEVER modify any *.mlapp file. They are zip archives whose code (matlab/document.xml)
  and layout (appdesigner/appModel.mat) must stay in sync; editing outside App Designer
  corrupts them. You MAY read the code with: unzip -p <file>.mlapp matlab/document.xml
- Behaviour must stay identical: same outputs for same inputs, same file formats, same
  saved-session compatibility, same GUI behaviour.
- Anything reached via feval/str2func (e.g. DATAtoBeExtracted feature functions) must
  remain visible to the MATLAB Compiler (%#function pragmas or an explicit registry).
  A previous bug was exactly this: feval-based feature functions missing from the binary.
- Do not change public function names/signatures without listing every call site,
  including call sites inside the .mlapp files.
- Use MISS_HIT (pip install miss_hit --break-system-packages) as your only static
  feedback: mh_lint, mh_style, mh_metric. Report before/after metrics.

### Working agreement derived from the constraints

1. **Plan → approval → small steps.** `REFACTOR_PLAN.md` is the plan of record. Do not start a
   stage without the maintainer's explicit approval of that stage.
2. **A change that needs a `.mlapp` edit is never made by Claude.** Claude ships the exact
   replacement text in `docs/app_edits/<stage>_<callback>.md`; the maintainer pastes it in
   App Designer. Afterwards Claude may *read* the result with `unzip -p` and diff it
   against the shipped text (read-only) — and must say that this proves textual equality
   only, not that the app runs.
3. **Every claim of correctness is phrased as "static check passed / maintainer must run X".**
   Never "tested", never "works".
4. **Report MISS_HIT before/after** (`mh_metric`, `mh_lint`, `mh_style`) for every PR, using
   the commands in §9.
5. Keep PRs small and independently mergeable (see the plan). Do not mix refactors with bug
   fixes: latent bugs are listed in `REFACTOR_PLAN.md §3.8` and are fixed only on request.

---

## 1. What the project is

MATLAB App Designer application for **comet assay** image analysis (DNA-damage assay):
load microscopy images (fluorescent or silver-stained), segment comets (manual freehand +
threshold, classic automatic, or U-Net), split each comet into head/tail, assign comets to
user-defined classes, extract 21 morphological/intensity features per comet to CSV, and
optionally train/apply a classical classifier (tree / kNN / naive Bayes / ECOC-SVM) on those
features. Deployed as standalone binaries (Windows/macOS/Linux, MATLAB Compiler) *and* run
from source. Version strings disagree: `app.version = 1.01` (project-file format version),
About dialog says "v1.4, May 06, 2026". Do not "fix" `app.version` — it is compared against
saved projects (see §4.4).

Licence: 3-clause BSD (`_license.txt`). Third-party code with its own licence files:
`bttnChoiseDialog.m`, `rotateAround.m`, `ginputax` (licence file only, no code found),
`AddTextToImage/BitmapFont/RasterizeText.m` (Daniel Warren, Oxford; header comments only).

Evidence for the MATLAB release used by the maintainer: `metadata/mwcorePropertiesReleaseInfo.xml`
inside the main `.mlapp` and `segmentationOptions.mlapp` says **R2026a Update 1 (Apr 20 2026)**;
the other three sub-apps were last saved with R2021a Update 5. A `.mlapp` saved by R2026a
cannot be opened by older App Designer versions.

---

## 2. Repository map

```
CometAnalyser_GUI_App.mlapp      Main app. 3,604 lines of code, 72 methods, 1 giant createComponents (728 lines).
Logo_withCT_BK255.png            Read with imread('Logo_withCT_BK255.png') at startup (relative path!).
Icon.png                         Not referenced from any .m / .mlapp code (verify: may be set as app icon in Compiler project).
CometAnalyser_Documentation_v20241015.pdf   User manual (outdated: says R2021a + deeplabv3plusLayers).
_license.txt, .gitattributes, .gitignore

functions/            29 .m + 4 sub-apps (.mlapp) — "app-aware" helpers called by the GUI
  classBrowser.mlapp        Class catalogue window (thumbnail grid). Reaches into mainApp.* directly.
  classNameInput.mlapp      Modal create/rename class dialog. Writes mainapp.pop_class / comet_handles.Classes.
  classificationOptions.mlapp   Modal dialog; writes mainApp.classificationMethod / ModelPath / metaDataPath.
  segmentationOptions.mlapp     Modal dialog; writes mainApp.comet_handles.segmentationOptions.
  openImageFolder.m         Load image stack(s) -> Imgs_Ori / Imgs_Stretched (+dialogs, waitbar, plotting)
  selecCometFunction.m      drawfreehand ROI -> ROI_processing
  clickOnCometSelection.m   click on existing mask -> ROI_processing
  ROI_processing.m          Build ROI*, MaskComet/MaskHead, scope image; identifies already-annotated comets
  addComet.m / removeComet.m   Write/erase comet IDs in Imgs_Stretched ch2/ch3, update Classes
  predictImageSegmentation.m  GUI's U-Net entry point: load model, sliding-window inference, post-process, write ch2/ch3
  createUnclassifiedClassForGreens.m   Promote automatic (ID 255) segmentations into class "Unclassified"
  clearAnnotationFunction.m Remove all annotations of the current image
  computeFeatures.m         Per-comet feature table; contains the ONLY feval (see §5)
  segmentComet.m / segmentHead.m / HistoTriangleThreshold.m   Core segmentation maths (pure functions)
  falseColorsComet.m, composeImage.m, composeClassImage.m, classFilteredImage.m   Pure image composition
  calcLargestInnerTriangleCentorid.m   Centroid used for labels/CSV (pure)
  checkFluorescentImages.m  Heuristic fluorescent-vs-silver detector (pure)
  checkMissingValues4comet_handles.m, classVersionControl.m, oldComposed2NewStretched.m
                            Legacy-project migration (pre-v1.0 "Imgs_Composed" projects)
  checkString.m, bttnChoiseDialog.m   UI input helpers
  showDataExtracted.m, clearSegmentationFunction.m, AddTextToImage.m, BitmapFont.m, RasterizeText.m
                            Unreferenced (dead) — see REFACTOR_PLAN.md §3.2
  license_*.txt

Segmentation/         14 .m — deep-learning + classic automatic segmentation, no GUI classes
  autoSegmentClassical.m    Threshold + per-blob ROI segmentComet/segmentHead (reads/writes app)
  postProcessSegmentation.m U-Net class map -> per-object segmentComet/segmentHead (pure-ish)
  semanticsegPatch.m        Sliding-window inference (pure; Deep Learning Toolbox)
  exportAnnotation.m        Imgs -> Images/*.tif (single) + Masks/*.png (0/127/255)
  preprocessPatchDataset.m  Full images -> 512x512 training patches (+ patchMetadata.mat)
  trainSemanticSegmentationModel.m        GUI "Train New Model": fine-tune a pre-trained U-Net (uses a `global`)
  trainSemanticSegmentationModelExpert.m  k-fold training with weight averaging; driven by run_expert_training.m
  augmentCometImage.m, partitionCometData.m, pixelLabelColorbar.m, weightedCrossEntropy.m (dead)
  oldTrainingDataTransform.m  PNG training set -> single TIFF (pre-v1.3 datasets)
  run_expert_training.m, preprocess_script.m   Developer scripts with hard-coded C:\Projects\... paths
  (the GUI's U-Net entry point predictImageSegmentation.m lives in functions/, not here.)

DATAtoBeExtracted/    21 feature functions data_*.m + helpers
  data_<Comet|Head|Tail>_<Feature>.m    Contract: OutValue = f(Maski_Origj, Maski_Cometj, Maski_Tailj,
                                         Maski_Headj, Intensity_MinMax_StretchedOrig), scalar result.
  MaxDiameterThroughCentroid.m (259 lines, NPath 60,480), ComputeMaskMaxTailj.m, rotateAround.m,
  AngleBetweenTwoPoints.m, AngleBetweenTwoVectors.m   Geometry helpers (not features)

DATAfunctionsRepository/data_TemplateFunction.m   Template users copy into DATAtoBeExtracted to add a
                                         feature (documented in the PDF manual — a supported workflow in
                                         source mode; must keep working).
```

Counts: 70 `.m` files + 5 `.mlapp` (75 code units), 11,548 lines of code in total as measured by
MISS_HIT (incl. comment/licence lines).

### How the GUI calls into the folders

* The app puts everything on the path at start-up: `if ~isdeployed, addpath(genpath(pwd)), end`
  (`CometAnalyser_GUI_OpeningFcn`, line 237). **Source mode therefore requires the current
  folder to be the repo root**; `computeFeatures` also uses the relative path
  `DATAtoBeExtracted` with `dir`. In the deployed binary everything comes from the CTF.
* Most helpers in `functions/` and `Segmentation/` take the **`app` handle** and read/write
  `app.comet_handles`, `app.selectedComet`, UI components (`app.scope`, `app.axes1`,
  `app.pop_class`, `app.text_Num`, …) and call back `app.appTextDlg(...)`. Because they touch
  UI components, those components and `comet_handles`/`selectedComet`/`CometIcon`/
  `imDatatipText`/`classBrowser_handle` must stay **public** properties of the app.
* Genuinely pure functions (take arrays, return arrays): `segmentComet`, `segmentHead`,
  `HistoTriangleThreshold`, `falseColorsComet`, `composeImage`, `composeClassImage`,
  `classFilteredImage`, `calcLargestInnerTriangleCentorid`, `checkFluorescentImages`,
  `computeFeatures` (modulo `msgbox` on error), all `DATAtoBeExtracted/*`, `semanticsegPatch`,
  `postProcessSegmentation`, `augmentCometImage`, `checkString`, `classVersionControl` (modulo waitbar).
* Sub-apps are constructed with the main app as argument and then mutate it
  (`classNameInput(app,[])` blocks via `uiwait`; `segmentationOptions` / `classificationOptions`
  are awaited by `waitfor`). `classBrowser` calls `removeComet(app.mainApp)`,
  `composeClassImage`, `classNameInput(app.mainApp, name)` and is called back by the main app
  through `recalcCatalog`, `refreshCatalogPlot`, `addClassToCatalog`, `removeClassFromCatalog`.

### Call sites of `.m` functions inside the `.mlapp` code

Line numbers refer to the text from `unzip -p <file> matlab/document.xml` (CDATA content) and
shift after any App Designer edit. Regenerate with the extraction snippet in §9.

| Function | Called from | Lines |
|---|---|---|
| `addComet` | main app | 664, 2513 |
| `autoSegmentClassical` | main app | 2691, 2707 |
| `calcLargestInnerTriangleCentorid` | main app | 323 |
| `checkMissingValues4comet_handles` | main app | 485 |
| `classFilteredImage` | main app | 2355 |
| `clearAnnotationFunction` | main app | 2576, 2643 |
| `clickOnCometSelection` | main app | 1913, 2510 |
| `composeImage` | main app | 509, 665, 705, 757, 794, 1925, 1987, 2026, 2178, 2194, 2355, 2379, 2577, 2631, 2698, 2714 |
| `composeImage` | classBrowser | 167, 177, 224, 275 |
| `composeClassImage` | classBrowser | 33 |
| `computeFeatures` | main app | 352 |
| `createUnclassifiedClassForGreens` | main app | 523, 2217 |
| `exportAnnotation` | main app | 2158 |
| `falseColorsComet` | main app | 898, 942, 994, 1046, 1089, 1131, 1180, 1230, 1282, 1367, 1418, 1468, 1522, 1569, 1615, 1662, 1713, 1755, 1804 |
| `oldTrainingDataTransform` | main app | 2828 |
| `openImageFolder` | main app | 554, 565, 578, 589 |
| `predictImageSegmentation` | main app | 2019, 2171 |
| `preprocessPatchDataset` | main app | 2739 |
| `removeComet` | main app 704; classBrowser 265 |
| `segmentComet` | main app | 975, 977, 1027, 1029, 1161, 1163, 1211, 1213, 1258, 1260, 1343, 1345, 1394, 1396, 1449, 1451, 1503, 1505, 1694, 1696, 1785, 1787 |
| `segmentHead` | main app | 884, 928, 1075, 1117, 1268, 1353, 1404, 1555, 1601, 1648, 1741 |
| `selecCometFunction` | main app | 815 |
| `trainSemanticSegmentationModel` | main app | 2121 |
| `checkString` | classNameInput | 32 |
| sub-apps `classBrowser(app)`, `classNameInput(app,[])`, `segmentationOptions(app)`, `classificationOptions(app)` | main app | 1833, 1952, 2146, 2236 |
| `classNameInput(app.mainApp, name)` | classBrowser | 282 |

Not called from any `.mlapp`: `showDataExtracted`, `clearSegmentationFunction`, `AddTextToImage`,
`BitmapFont`, `RasterizeText`, `weightedCrossEntropy`, `data_TemplateFunction`,
`run_expert_training` (named only inside a help-text string), `preprocess_script`.
Everything else is reached only through the call chains above.

---

## 3. Data flow: image loading → exported results

```
File > Open (silver / fluorescent)                       Menu_File_OpenS / OpenF -> openImageFolder(app)
  uigetfile -> dir(<folder>/*.<ext>) -> imread each image; channel choice dialog (R,G,B,gray);
  all images must be same size; converted to uint8 -> Imgs_Ori  [H W 1 N] uint8
  min/max over the whole stack -> linear stretch to 0..255 -> Imgs_Stretched [H W 3 N] uint8
     ch1 = stretched grey, ch2 = comet-ID layer (0), ch3 = head-ID layer (0)
  silver-stained: imcomplement() on BOTH Imgs_Stretched and Imgs_Ori (inverted after stats were taken)
  checkFluorescentImages() heuristic; asks "are you sure?" on mismatch
  stores IntensityMin/MaxValOrig (c,d) and ...Stretched (a=0,b=255) used later to un-stretch features

Segmentation (any combination)
  Manual:  but_SelectComet -> selecCometFunction (drawfreehand, >625 px) -> ROI_processing
             ROI = median5x5 + average3x3 filtered crop; segmentComet (+ segmentHead if type 'with tail and head')
             -> comet_handles.ROIori/ROIoriFiltered/ROIsegm/MaskComet/MaskHead/ROI_ULCyx_DRCyx, preview in app.scope
           threshold/dilation +/- / reset / sliders, threshold-mode dropdowns, "fit freehand" checkbox
             = 19 callbacks that each re-run segmentComet/segmentHead on the stored ROI (see REFACTOR_PLAN §3.1)
           but_CometAdd -> addComet: ID = smallest free value in 1..254 in ch2 (and ch3 for head pixels);
             Classes.(name).Members(end+1) = {ImName, cometID}; FlagNewComets++; uniqueIdentifier = now
             (autosave via uisave when FlagNewComets >= AutoSaveEveryNComets)
  Click an existing mask -> clickOnCometSelection -> ROI_processing (loads comet back into scope for editing/removal)
  Classic automatic: autoSegmentClassical(app,'single'|'multi')  [only on images whose ch2 is all zero]
  U-Net automatic:   predictImageSegmentation(app,'single'|'multi') -> semanticsegPatch (sliding window, stride = patch/2)
                       -> postProcessSegmentation -> per-object segmentComet/segmentHead
  Both automatic methods write ID 255 (shown green/magenta, "not yet classified") into ch2/ch3.
  "Save segmentations to 'Unclassified' class" -> createUnclassifiedClassForGreens: loops
     clickOnCometSelection + addComet(app,'Unclassified') to turn 255-objects into real IDs.

Classes: comet_handles.Classes.(className).{Members(k).{ImName,cometID}, ID}; className is user text used
  as a dynamic struct field name (validated by checkString: non-empty, not already in the dropdown, no whitespace, first character a non-digit word character).

Export Measurements (Analysis menu) -> Menu_Analysis_ExpMeasurements_Callback  [170 lines, inline]
  require EMPTY output folder; ignore ID-255 objects; for each image / each comet ID:
     find class by (ImName, cometID); crop bounding box from Imgs_Ori / ch2 / ch3; tail = comet - head;
     zero-pad masks by max(h,w)+2 on every side; centroid = calcLargestInnerTriangleCentorid
     computeFeatures(...) -> struct with 9 metadata fields + 21 features  (feval loop, §5)
  struct array -> struct2table; first row = "identifier row" (ImageName='Measurement Identifier:',
     CometID = uniqueIdentifier, every other column NaN)
  writetable -> <folder>/dataExtracted_<yyyymmddTHHMMSS>.csv ; app.metaDataPath = that path
  <folder>/LabeledFigures/<image name>  (stretched image, comet pixels green=150, IDs drawn with insertText)
Export Comet Snapshots  -> <folder>/CometSnapshots/<class>/Comet_Image_<i>_<class>.tiff
Export Annotations      -> exportAnnotation: <folder>/Images/<name>.tif (single, 0..1) + <folder>/Masks/<name>.png (0 bg, 127 tail, 255 head)
Save Project            -> uisave of variable `comet_handles` (transient ROI fields blanked first)

Deep-learning loop (source or deployed)
  Export Annotations -> Preprocessing Training set (preprocessPatchDataset, opts hard-coded in the callback:
     512x512, 10 patches/img, fgProb 0.5, seed 42) -> Train New Model (trainSemanticSegmentationModel: fine-tune of an
     existing .mat model, hyper-parameters from Segmentation-Training-Options) -> model .mat -> Image/Dataset Segmentation NN.
  Developer-only: run_expert_training.m (k-fold, weight averaging) — not reachable from a compiled app.

Classification
  Classification - Training Options (dialog): classifier method, optional pre-trained classifier .mat
     (variable `modelToSave`), measurement CSV path.
  Train Classifier: readtable(CSV); rows whose CometClass contains a user class (not 'Unclassified');
     X = columns 10:end  (<- hard-coded: 9 metadata columns), Y = CometClass; fitctree/fitcknn/fitcnb/fitcecoc with
     OptimizeHyperparameters='auto' (Bayesian optimisation => non-deterministic).
  Prediction (single image, overlay) / Classification (whole project): need a CSV whose identifier row
     matches app.comet_handles.uniqueIdentifier (i.e. no add/remove since the export), predict on
     'Unclassified' rows, then clickOnCometSelection + addComet(label) per comet above the user threshold.
```

---

## 4. Application state

### 4.1 App properties (`CometAnalyser_GUI_App.mlapp`)

| Property | Access | Meaning | Written by | Read by |
|---|---|---|---|---|
| `comet_handles` | public | **The whole data model** (struct, §4.2) | main app (≈525 refs), addComet, removeComet, openImageFolder, ROI_processing, selecCometFunction, clickOnCometSelection, createUnclassifiedClassForGreens, clearAnnotationFunction, autoSegmentClassical, predictImageSegmentation, classNameInput, segmentationOptions, classBrowser (`IndImgShown`) | everything |
| `selectedComet` | public | `.className`, `.param` (Members entry or `{cometID=255, ImName, coor}`), `.param.coor` | main app, ROI_processing, clickOnCometSelection, removeComet, addComet, openImageFolder, selecCometFunction, createUnclassifiedClassForGreens, classBrowser | same |
| `CometIcon` | public | logo image shown in the scope when idle | OpeningFcn | main app, classBrowser, helpers |
| `imDatatipText` | public | hover label handle | main app, addComet, removeComet, classBrowser | same |
| `classBrowser_handle` | public | singleton child app | main app | main app, classBrowser (on close) |
| `classCreationSuccessor` | public | result flag of classNameInput | classNameInput | main app |
| `metaDataPath` | public | measurement CSV path | main app (export), classificationOptions | main app (train/predict), classificationOptions |
| `classificationMethod`, `classificationModelPath` | public | classifier options | classificationOptions | main app |
| `ProjectName`, `SegmentationBool` | public | **write-only** (never read) | main app | — |
| `tempFig`, `imContrastHandles`, `newMaxIntensity`, `newMinIntensity` | public | brightness/contrast dialog plumbing | main app (+ `setMaxIntensity/setMinIntensity`) | main app |
| `version` | public | project format version (1.01) | — | main app (load compare) |
| `delay` | public | hover throttle timestamp (datenum) | main app, classBrowser | main app |
| `calculating` | private | hand-rolled re-entrancy lock (89 refs) | main app | main app |
| `ClassifierModel` | private | trained/loaded classifier object | main app | main app |
| `classNameInputHandle`, `classificationTrainingOptions_handle`, `segmentationTrainingOptions_handle` | private | dialog handles | main app | main app |

### 4.2 `comet_handles` fields (43 distinct fields; heuristic read/write scan, verify before relying)

Initialised in `reset_Comet_Handles` (main app lines 119–171). Saved verbatim in project files.

| Group | Fields | Writers | Notes |
|---|---|---|---|
| Image data | `Imgs_Ori` [H W 1 N], `Imgs_Stretched` [H W 3 N], `NumImages`, `ImgsNames`, `dirList`, `ImageSize`, `ImageFormat`, `PathInputFolderOriginal`, `FluorescenceImages`, `IntensityMin/MaxValOrig`, `IntensityMin/MaxValStretched` | openImageFolder, main app (load, remove image, brightness/contrast), checkMissingValues… | `Imgs_Stretched` is mutated by 11 functions (addComet, removeComet, clearAnnotation…, clickOnCometSelection, ROI_processing, autoSegmentClassical, predictImageSegmentation, classVersionControl, …) |
| Navigation | `IndImgShown`, `h_GUIhelpA` | main app, createUnclassifiedClassForGreens, classBrowser | `IndImgShown` is also temporarily overwritten by loops |
| Classes | `Classes`, `ClassCounter`, `ClassID` (write-only) | main app, classNameInput, addComet, removeComet, clearAnnotationFunction, clickOnCometSelection, classVersionControl | Class names are dynamic field names |
| ROI session (transient) | `ROIshown`, `ROIori`, `ROIoriFiltered`, `ROIsegm`, `MaskComet`, `MaskHead`, `ROI_ULCyx_DRCyx`, `CurrentCometHead_YrowXcol` (write-only), `SelectACometOngoing`, `LoadImagesOngoing`, `flag_CometFitFreehand` | ROI_processing, selecCometFunction, createUnclassifiedClassForGreens, main app | Blanked on save (lines 599–611) |
| Segmentation parameters | `flag_CurrentCometType` (1 no tail, 2 no head, 3 both), `flag_ThresholdMode`, `flag_ThresholdHeadMode` (1 Otsu, 2 Triangle, 3 mean), `CometThAddFactor`, `CometSizeDiskDilation`, `HeadThAddFactor`, `HeadSizeDiskDilation`, `ROIminNumPixels` (=625) | main app only | Read by ROI_processing, autoSegmentClassical, predictImageSegmentation |
| NN options | `segmentationOptions.{modelPath,MaxEpoch,MiniBatchSize,ValidationPatience,ExecutionEnvironment,InitialLearnRate,minObjectSize,closingRadius}` (strings for the first 6!) | main app, segmentationOptions dialog | `modelPath` is overwritten after training / model pick |
| Housekeeping | `AutoSaveEveryNComets`, `FlagNewComets`, `uniqueIdentifier`, `version` | main app, addComet, removeComet | `uniqueIdentifier = str2double(erase(datestr(now,30),'T'))` ties a measurement CSV to the exact annotation state |

### 4.3 Mask-layer encoding (`Imgs_Stretched(:,:,2:3,i)`, uint8)

`0` = background · `1…254` = comet ID (ch2: whole comet, ch3: head pixels of that comet) ·
`255` = automatic segmentation not yet assigned to a class (green tail / magenta head in `composeImage`).
At most 254 comets per image (`addComet` errors when the next free ID would be 255).

### 4.4 Persistence contracts (file formats — treat as public API)

| Artifact | Format | Producer → consumer | Compatibility hazards |
|---|---|---|---|
| Project | `.mat` containing struct `comet_handles` (uisave) | Save Project → Load Project | Load compares `comet_handles.version ~= app.version (1.01)`; mismatching/absent version goes through `checkMissingValues4comet_handles` (+`classVersionControl`, needs legacy `Imgs_Composed`). Loop: if `PathInputFolderOriginal` is not a folder the user is asked until a folder is given. Never rename/remove fields. |
| Measurement | `dataExtracted_<yyyymmddTHHMMSS>.csv`, header: `ImageName,CometID,CometClass,centroidX,centroidY,xL,xH,yL,yH` then 21 `data_*` names in `dir()` (ASCII) order; row 1 is the identifier row | export → train/predict/classify | `10:end` slicing; `features.CometID(1)==uniqueIdentifier` equality on a 14-digit (~2e13) double read back from CSV; column order = alphabetical file names |
| Classifier | `.mat` with variable `modelToSave` (classification object) | Export Classifier → options dialog | uses `ModelParameters.Method` ∈ {Tree,KNN,NaiveBayes,ECOC} |
| Segmentation model | `.mat` with `net`\|`netFinal`\|`netAvg`, `classNames`, `patchSize` (+`imageSize`,`testIoU`,`trainingParams`) | training → `predictImageSegmentation`/`semanticsegPatch` | Class order Head, Tail, Background; label IDs 255/127/0 |
| Annotation dataset | `Images/*.tif` single-precision [0,1]; `Masks/*.png` uint8 0/127/255 | exportAnnotation → preprocessPatchDataset | |
| Patch dataset | `Images/*.tif`, `Masks/*.png`, `patchMetadata.mat` | preprocessPatchDataset → training | |
| Snapshots / labelled figures | `CometSnapshots/<class>/Comet_Image_<i>_<class>.tiff`, `LabeledFigures/<imgname>` | export | |

---

## 5. Dynamic calls and Compiler implications

Search result across all `.m` and all `.mlapp` code: **one `feval`, no `str2func`, no `eval`/`evalin`/
`assignin`.** Dynamic behaviour that matters for MATLAB Compiler:

| # | Where | What | Compiler implication |
|---|---|---|---|
| 1 | `functions/computeFeatures.m:133` `feval(functionNameNum, …)` | Calls the 21 feature functions by name | Names are invisible to the dependency analysis. Currently made visible by **21 `%#function data_*` pragmas** (lines 49–69). Verified in this session by script: pragma list = hard-coded `FunctionList` in the `isdeployed` branch = files in `DATAtoBeExtracted/data_*.m` (all 21, same alphabetical order). **Three lists must be kept in sync by hand.** |
| 2 | `computeFeatures.m:107` `dir(fullfile('DATAtoBeExtracted','data_*.m'))` (source mode only) | Auto-discovers user-added features (documented in the manual) | Relative to the **current folder**; fails with an English error telling the user to copy the folder if cwd is wrong. A binary never sees user-added features: the deployed list is fixed at compile time. Do not remove this branch — it is the documented extension mechanism. |
| 3 | `computeFeatures.m` `Table.(functionNameNum){1,1} = Value` | Feature name = file name = CSV column name | Renaming a feature function changes the CSV schema. |
| 4 | Feature functions call each other **statically** (`data_Head_PercentDNA` → `data_Comet_Sum_Intensities`, …) | | Visible to the Compiler. |
| 5 | `CometAnalyser_GUI_OpeningFcn:237` `if ~isdeployed, addpath(genpath(pwd)), end` | Source-mode path setup | Meaningless in the binary; the CTF supplies the path. |
| 6 | `isdeployed` branches: `computeFeatures.m:84,127`, main app 2075 (help text), 2595 (`imcontrast` child index), `trainSemanticSegmentationModel.m` (`Plots='none'` when deployed) | Behaviour differs between source and binary | Anything refactored near these must be tested in the **compiled** app too. |
| 7 | `Class names` → `comet_handles.Classes.(name)` dynamic field names | | Not a Compiler issue; a data-model one (names restricted by `checkString`). |
| 8 | Function handles `@readPatchImage`, `@(d) augmentCometImage(d, augParams)`, `@(Y,T) combinedLoss(…)`, `@(src,event) app.setMaxIntensity(…)` | | Anonymous functions / handles to named functions are visible to the dependency analysis. |
| 9 | `load(<user .mat>)` of `net`/`dlnetwork`, classification objects (`modelToSave`) | | Needs the class definitions of Deep Learning / Statistics toolboxes at run time; those toolboxes must be part of the compile *(verify)*. |
| 10 | `imread('Logo_withCT_BK255.png')` (relative path) | Data file | Must be listed as an additional file in the Compiler project, otherwise the binary fails at start-up. `Icon.png` is not referenced from code. |
| 11 | `findobj('Tag','window max edit')`, `imContrastHandles.Children(2..5)` (BrightnessContrast) | Relies on `imcontrast` internals | Fragile across releases; differs deployed vs. source. |
| 12 | `memory` (Windows-only, guarded by `ispc`) in `predictImageSegmentation` | | Availability in compiled apps *(verify)*. |
| 13 | `*.prj` and `StandaloneCometAnalyser/` are **git-ignored** | | The Compiler project (entry point, additional files, packaged toolboxes) is not in version control; its content is unknown to this analysis. |

Rule for new code: any new function reached by name string must either be a static call/handle or be
added to **all three** places in (1), with the consistency test described in `REFACTOR_PLAN.md` stage S3.

---

## 6. Required toolboxes (inferred from function usage) and MATLAB version

| Product | Evidence (functions actually used) | Listed in About dialog? |
|---|---|---|
| MATLAB (base) | App Designer, `uifigure`, `readtable/writetable`, `Tiff`, `delaunayTriangulation`, `reducepoly`, … | yes |
| **Image Processing Toolbox** | `regionprops, bwlabel, bwareaopen, imfill, imdilate, imerode, imclose, strel, imbinarize, graythresh, imhist, medfilt2, imgaussfilt, imfilter, fspecial, bwselect, bwmorph, bwtraceboundary, imwarp, randomAffine2d, affineOutputView, imnoise, imresize, imrotate, padarray, drawfreehand, imcontrast, labeloverlay, jaccard, imshow` | yes |
| **Computer Vision Toolbox** | `insertText` (export of labelled figures), `insertObjectAnnotation` (prediction overlay), `pixelLabelDatastore`, `countEachLabel`, `unet` | **NO — missing from the About text and the manual** |
| **Deep Learning Toolbox** | `trainnet, trainingOptions, dlnetwork, dlarray, dlupdate, crossentropy, stripdims, extractdata, warmupLearnRate, piecewiseLearnRate`, `.Learnables` | yes |
| **Statistics and Machine Learning Toolbox** | `fitctree, fitcknn, fitcnb, fitcecoc, predict`, `OptimizeHyperparameters` (Bayesian optimisation) | yes |
| Parallel Computing Toolbox | `gpuDevice, gpuArray, gather` — all optional (GPU inference/training); wrapped in try/catch in `predictImageSegmentation`, but `semanticsegPatch(…, useGPU)` and training with `ExecutionEnvironment` use it when available | no (optional) |

**MATLAB version: `<<< PLACEHOLDER — maintainer to confirm >>>`**
Inferred, not verified: development release **R2026a** (from `.mlapp` metadata and the About
dialog). The About dialog's toolbox *version numbers* (IPT 11.2, DLT 14.2, Stats 12.1) are R2020b/R2021a
values and are stale. Code needs at least `trainnet` (R2023b), `unet` function (R2024a), name=value
arguments, and the learn-rate-schedule objects `warmupLearnRate/piecewiseLearnRate`
(I believe R2024b) *(verify)* ⇒ practical lower bound is probably **R2024b**, but the manual still
advertises R2021a. The sub-app files record `minimumSupportedMATLABRelease R2018a`.

---

## 7. Known traps for anyone editing code here

* **Encodings and line endings are mixed across the 70 `.m` files:** 33 are Latin-1/CP1252
  (typically with `©` in the licence header or `—` mojibake in comments), 27 UTF-8, 10 pure ASCII;
  39 use CRLF, 31 LF; `.gitattributes` has `* text=auto`. Never run a blanket reformatter or
  re-save files with an editor that changes encoding/EOL. `Write`/`Edit` tools refuse non-UTF-8
  files; edit those with byte-safe commands. `BitmapFont.m` contains raw Latin-1 characters in a
  string literal (dead code).
* **Extracting `.mlapp` code:** the code is in a `<![CDATA[…]]>` block. Do **not** strip tags with `sed`
  (it deletes `<` and `>` operators). Use a CDATA-aware extractor, e.g.
  `python3 -I -c "import zipfile,re,sys;x=zipfile.ZipFile(sys.argv[1]).read('matlab/document.xml').decode();print(re.search(r'<!\[CDATA\[(.*?)\]\]>',x,re.S).group(1))" CometAnalyser_GUI_App.mlapp`.
  Always write extracts outside the repo.
* `app` is a **handle** object: functions that receive it mutate it in place. A "pure" rewrite that
  takes/returns `comet_handles` by value changes copy-on-write behaviour of the large 4-D `uint8`
  arrays (`Imgs_Ori`, `Imgs_Stretched`); pass slices, not the whole struct, where possible.
* Several callbacks rely on **`BusyAction='cancel'` / `Interruptible='off'`** on components and
  on the hand-rolled `app.calculating` flag; the `q` key force-unlocks the GUI
  (`KeyPressFcn`). These are behaviour — keep them.
* The GUI figure property is `figure1`, not `UIFigure`; code calling `app.UIFigure` currently errors
  (see plan §3.8).
* Function length numbers from MISS_HIT include header comments and licence blocks (about 20 lines per file).

---

## 8. Conventions to follow in new code (proposal — adopt only after plan approval)

* New UI-free logic goes in a new top-level folder (proposed `core/`), plain functions, no `app`
  argument, no dialogs/waitbars/figures, inputs/outputs are arrays/structs/tables. The Compiler
  project must have this folder added to its path *(maintainer action)*.
* Existing public functions keep their names and signatures; they become thin adapters.
* No new `global`, `evalin`, `eval`, `feval`-by-string. If a string→function lookup is unavoidable,
  use an explicit registry of function handles **and** keep `%#function` pragmas.
* Everything the app persists keeps its field names (see §4.4).

---

## 9. Commands (this environment: Linux, Python, no MATLAB)

```bash
pip install miss_hit --break-system-packages      # 0.9.44 was used for the baseline

# metrics / lint / style on the plain .m files
mh_metric --ignore-config --single --worst-offenders 12 --text out/metric.txt functions Segmentation DATAtoBeExtracted DATAfunctionsRepository
mh_metric --ignore-config --single --json out/metric.json functions Segmentation DATAtoBeExtracted DATAfunctionsRepository   # (--text and --json are mutually exclusive)
mh_lint   --ignore-config --brief --single functions Segmentation DATAtoBeExtracted DATAfunctionsRepository
mh_style  --ignore-config --brief --single functions Segmentation DATAtoBeExtracted DATAfunctionsRepository

# .mlapp code: extract read-only copies OUTSIDE the repo, then run the same tools on them
mkdir -p "$TMPDIR/mlapp_extract"
for f in CometAnalyser_GUI_App.mlapp functions/*.mlapp; do
  python3 -I tools/extract_mlapp.py "$f" "$TMPDIR/mlapp_extract"     # tools/extract_mlapp.py is proposed in plan stage S0
done
mh_metric --ignore-config --single --text out/metric_mlapp.txt "$TMPDIR/mlapp_extract"
```

MISS_HIT reads files as CP1252 by default (fine for metrics; UTF-8 files show as extra "unicode"
style findings). Per-directory `miss_hit.cfg` files with `metric "cyc": limit N` are honoured and
`mh_metric --ci` returns non-zero on violation (checked in a scratch copy; this is the ratchet
mechanism proposed in the plan).

Baseline numbers are in `REFACTOR_PLAN.md §1`.

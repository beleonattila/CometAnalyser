# App Designer changes to review

Pick what you like. Skip the rest. Every item works on its own, unless it says "needs".

**How to apply one item**

1. Open the `.mlapp` in App Designer, Code View.
2. Go to the callback named in the item (Ctrl+F).
3. Replace the lines under **Find** with the lines under **Replace with**.
   For "whole body" items: keep the `function` and `end` lines, replace what is between them.
4. Save, run, do the check.

Make a copy of the `.mlapp` files first (or commit).

## Overview

| Item | File | What you get | Risk | My advice |
|---|---|---|---|---|
| F1 | main app | "Transform Old Training Set" and "Train New Model" stop crashing | low | **take** |
| F2 | main app | Removing a comet works while Class Browser is open | low | **take** |
| F3 | main app | Cancel in "Load Project" no longer wipes the open project | low | **take** |
| F4 | main app | Classification: outdated file no longer crashes, SVM threshold works | medium | **take** |
| F5 | main app | Classifier options no longer lock the app when there are no classes | low | **take** |
| F6 | main app | No false "Model saved.", no console noise | low | **take** |
| F7 | main app | Cancel in "Export Snapshots" really cancels | low | **take** |
| F8 | main app | Export Measurements no longer crashes when a class is empty | low | **take** |
| F9 | main app | "Fit freehand" box uses your head threshold method and right colours | low | **take** |
| F10 | main app | Prediction / Classification without a measurement file: message, not a crash | low | **take** |
| F11 | main app | Auto-save question shows a line break, not `\n` | low | optional |
| F12 | main app | About window: right toolbox list | low | **take** |
| B1 | classBrowser | Removing several selected comets removes all, not only the first | medium | **take** |
| B2 | classBrowser | Cancel in "Rename Class" no longer throws an error | low | **take** |
| B3 | classBrowser | Deleting class `A` no longer hides class `AB` in the browser | low | **take** |
| C1 | main app | 18 callbacks: about 800 lines become 18 | medium | optional |
| C2 | main app | "Open fluorescent" / "Open silver" share one function | low | optional |

F = fix in the main app, B = fix in the Class Browser, C = clean-up only (same behaviour).

---

# Fixes: main app (`CometAnalyser_GUI_App.mlapp`)

## F1. `app.UIFigure` does not exist

The window is called `figure1`. These two menu items stop with an error today.

Where: `TrainNewModelMenuSelected` (1 time), `TransformOldTrainingSetMenuSelected` (5 times).
Use Find and Replace for all 6.

<!-- edit file=CometAnalyser_GUI_App id=F1 mode=token count=6 -->
**Find**
```matlab
(app.UIFigure,
```
**Replace with**
```matlab
(app.figure1,
```

Check: Transform Old Training Set, pick two folders. A confirm box must open.

## F2. Class Browser refresh gets one input too many

Where: `but_CometRemove_Callback`, near the end.

<!-- edit file=CometAnalyser_GUI_App id=F2 -->
**Find**
```matlab
app.classBrowser_handle.recalcCatalog(app, 0);
```
**Replace with**
```matlab
app.classBrowser_handle.recalcCatalog(0);
```

Check: open Class Browser, remove a comet in the main window. No error, thumbnail is gone.

## F3. Load Project: ask for the file first, then clear

Today the open project is wiped before the file window opens. Cancel = data lost.

Where: `Menu_File_LoadData_Callback`.

<!-- edit file=CometAnalyser_GUI_App id=F3 -->
**Find**
```matlab
reset_Comet_Handles(app)
resetComponents(app);

[fileName, PathInputFolder] = uigetfile({'*.mat;'}, 'Select a previously saved datased (.mat)', 'MultiSelect', 'off');
if ~isempty(PathInputFolder) && all(PathInputFolder~=0)
```
**Replace with**
```matlab
[fileName, PathInputFolder] = uigetfile({'*.mat;'}, 'Select a previously saved dataset (.mat)', 'MultiSelect', 'off');
if ~isempty(PathInputFolder) && all(PathInputFolder~=0)
    reset_Comet_Handles(app)
    resetComponents(app);
```

Check: open a project, Load Project, Yes, then Cancel. The project must still be there.

## F4. Classification: two bugs

Where: `ClassificationMenu_2Selected`.

**F4a.** The text says "value >= 0" for SVM, but the code only accepts 0.5 to 1.

<!-- edit file=CometAnalyser_GUI_App id=F4a -->
**Find**
```matlab
if isnan(answer)
    warnString = {'Threshold must be numeric between 0.5 and 1!'};
    appTextDlg(app, warnString, 'Message', 'warn')
else
    if answer < 0.5 || answer > 1
        warnString = {'Threshold must be numeric between 0.5 and 1!'};
        appTextDlg(app, warnString, 'Message', 'warn')
    else
        userThershold = answer;
    end
end
```
**Replace with**
```matlab
isSVM = strcmp(app.ClassifierModel.ModelParameters.Method,'ECOC');
if isnan(answer) || answer < classifierThershold || (~isSVM && answer > 1)
    if isSVM
        warnString = {'Threshold must be a number, 0 or higher!'};
    else
        warnString = {'Threshold must be numeric between 0.5 and 1!'};
    end
    appTextDlg(app, warnString, 'Message', 'warn')
else
    userThershold = answer;
end
```

**F4b.** With an outdated measurement file the code uses a progress bar that was never made.
It crashes and the menus stay locked (until you press `q`).

<!-- edit file=CometAnalyser_GUI_App id=F4b -->
**Find**
```matlab
        appTextDlg(app, error, 'Message', 'error')
    end
    if ishandle(wb), close(wb), end
```
**Replace with**
```matlab
        appTextDlg(app, error, 'Message', 'error')
        app.calculating = 0;
        return
    end
    if ishandle(wb), close(wb), end
```

Check: export measurements, add one comet, run Classification. You get the "outdated" message and the menus still work.

## F5. Classifier options: remove a check that cannot work

The check never runs (its first test is always false), and its message uses a variable that does
not exist. Do **not** repair it: Classification already offers to create missing classes, and a
working check here would block that. What it does today: with no classes in the project it
crashes and locks the menus.

Where: `ClassificationTrainingOptionsMenuSelected`. Delete these lines.

<!-- edit file=CometAnalyser_GUI_App id=F5 -->
**Find**
```matlab
classNames = setdiff(fieldnames(app.comet_handles.Classes),'Unclassified');
if ~isprop(app.ClassifierModel,'ClassNames') && ~isempty(setdiff(data.modelToSave.ClassNames,classNames))
    app.ClassifierModel = [];
    errorString = ['Required class name does not exist in this project. Make sure that you created all the classes';''; 'Required Class names:'; modelToSave.ClassNames];
    appTextDlg(app, errorString, 'Message', 'error')
    app.calculating = 0;
    return
end
```
**Replace with**
```matlab
```

Check: new project without classes, pick a saved classifier in the options. No error.

## F6. Train / Export Classifier: small things

**F6a.** Prints `ans = 1` in the console. Where: `TrainClassifierMenuSelected`, first lines.

<!-- edit file=CometAnalyser_GUI_App id=F6a -->
**Find**
```matlab
app.calculating = 1;
app.calculating
```
**Replace with**
```matlab
app.calculating = 1;
```

**F6b.** Same function, near the end.

<!-- edit file=CometAnalyser_GUI_App id=F6b -->
**Find**
```matlab
app.calculating = 0;
app.calculating
```
**Replace with**
```matlab
app.calculating = 0;
```

**F6c.** Same function. Buttons are given in the wrong form (works, but shows a warning and an extra "Cancel" button).

<!-- edit file=CometAnalyser_GUI_App id=F6c -->
**Find**
```matlab
questAnswer = questdlg(warnText,'Re-train',{'Yes','No','No'});
```
**Replace with**
```matlab
questAnswer = questdlg(warnText,'Re-train','Yes','No','No');
```

**F6d.** "Model saved." is shown even after Cancel. Where: `ExportClassifierMenuSelected`.

<!-- edit file=CometAnalyser_GUI_App id=F6d -->
**Find**
```matlab
        save(fullfile(path,fileName),'modelToSave')
    end
else
    warnString = {'Train a classifier first!'};
    appTextDlg(app, warnString, 'Message', 'warn')
end
helpdlg('Model saved.')
```
**Replace with**
```matlab
        save(fullfile(path,fileName),'modelToSave')
        helpdlg('Model saved.')
    end
else
    warnString = {'Train a classifier first!'};
    appTextDlg(app, warnString, 'Message', 'warn')
end
```

Check: Export Classifier, press Cancel. No "Model saved." message.

## F7. Export Snapshots: Cancel must cancel

Today Cancel still writes the files.

Where: `Menu_Analysis_ExpSnapshots_Callback`.

<!-- edit file=CometAnalyser_GUI_App id=F7 -->
**Find**
```matlab
if strcmp(answer,'Continue')
    mkdir(fullfile(selpath,'CometSnapshots'));
end
```
**Replace with**
```matlab
if ~strcmp(answer,'Continue')
    return
end
```

Check: export twice to the same folder, press Cancel the second time. File dates must not change.

## F8. Export Measurements: skip empty classes

If a class was created but has no comet yet, the export can crash (when that class comes first).

Where: `Menu_Analysis_ExpMeasurements_Callback`.

**F8a.**

<!-- edit file=CometAnalyser_GUI_App id=F8a -->
**Find**
```matlab
for k = 1:numel(classNames)
    imFileter = strcmp({app.comet_handles.Classes.(classNames{k}).Members.ImName},ImgsNames{i});
```
**Replace with**
```matlab
for k = 1:numel(classNames)
    if isempty(app.comet_handles.Classes.(classNames{k}).Members)
        continue
    end
    imFileter = strcmp({app.comet_handles.Classes.(classNames{k}).Members.ImName},ImgsNames{i});
```

**F8b.** Progress bar value must be 0 to 1.

<!-- edit file=CometAnalyser_GUI_App id=F8b -->
**Find**
```matlab
wb = waitbar(n-1,wb,'Saving measurement file. Please wait...');
```
**Replace with**
```matlab
wb = waitbar(1,wb,'Saving measurement file. Please wait...');
```

Check: create class A (empty), then class B with comets. Export must finish.

## F9. "Fit freehand" checkbox

It always used Otsu for the head, also when you chose Triangle. It also hid or showed the head
colour by the wrong setting. All other controls do it right.

Where: `check_CometFitFreehand_Callback`. Note: masks can change a little if your head method is
not Otsu. That is the fix.

**F9a.**

<!-- edit file=CometAnalyser_GUI_App id=F9a -->
**Find**
```matlab
[MaskHead, ~] = segmentHead(ROIoriFiltered, MaskComet, app.comet_handles.HeadThAddFactor, app.comet_handles.HeadSizeDiskDilation);
```
**Replace with**
```matlab
[MaskHead, ~] = segmentHead(ROIoriFiltered, MaskComet, app.comet_handles.HeadThAddFactor, app.comet_handles.HeadSizeDiskDilation, app.comet_handles.flag_ThresholdHeadMode);
```

**F9b.**

<!-- edit file=CometAnalyser_GUI_App id=F9b -->
**Find**
```matlab
ROIcomposed = falseColorsComet(ROIori, logical(MaskHead), logical(MaskComet), app.comet_handles.flag_CometFitFreehand);
```
**Replace with**
```matlab
ROIcomposed = falseColorsComet(ROIori, logical(MaskHead), logical(MaskComet), app.comet_handles.flag_CurrentCometType);
```

Check: head method Triangle, select a comet with tail and head, tick and untick the box. After untick the head must look as before.

## F10. No measurement file: show a message

A loaded classifier without a measurement file crashes. Classification also locks the menus.

**F10a.** Where: `PredictionMenuSelected`, first line of the body.

<!-- edit file=CometAnalyser_GUI_App id=F10a -->
**Find**
```matlab
function PredictionMenuSelected(app, event)
    if ~isempty(app.ClassifierModel)
```
**Replace with**
```matlab
function PredictionMenuSelected(app, event)
    if ~isempty(app.ClassifierModel) && (isempty(app.metaDataPath) || ~isfile(app.metaDataPath))
        app.PredictionMenu.Checked = 'off';
        appTextDlg(app, {'Missing measurements.'; 'Please export them using the Analysis menu.'}, 'Message', 'warn')
        return
    end
    if ~isempty(app.ClassifierModel)
```

**F10b.** Where: `ClassificationMenu_2Selected`, first lines.

<!-- edit file=CometAnalyser_GUI_App id=F10b -->
**Find**
```matlab
function ClassificationMenu_2Selected(app, event)
    if ~app.calculating
```
**Replace with**
```matlab
function ClassificationMenu_2Selected(app, event)
    if ~app.calculating && ~isempty(app.ClassifierModel) && (isempty(app.metaDataPath) || ~isfile(app.metaDataPath))
        appTextDlg(app, {'Missing measurements.'; 'Please export them using the Analysis menu.'}, 'Message', 'warn')
        return
    end
    if ~app.calculating
```

Check: load a classifier, leave the measurement field empty, start Classification.

## F11. Auto-save question

`\n` is shown as text. Where: `OptionsMenuSelected`.

<!-- edit file=CometAnalyser_GUI_App id=F11 -->
**Find**
```matlab
answer = inputdlg('Set the number of newly added comets are required to the software to ask for an quick save:\n The number must be numeric value between [0 to 100]','Auto-save frequency',1,"10");
```
**Replace with**
```matlab
answer = inputdlg(sprintf('Ask to save after this many new comets.\nEnter a number from 0 to 100 (0 = never ask).'),'Auto-save frequency',1,{num2str(app.comet_handles.AutoSaveEveryNComets)});
```

Note: the box now shows your current value, not always 10.

## F12. About window

Computer Vision Toolbox is needed but not listed. The version numbers are old. The license text
still has the empty `<copyright holder>` field. Where: `Menu_Help_About_Callback`.

**F12a.**

<!-- edit file=CometAnalyser_GUI_App id=F12a -->
**Find**
```matlab
'MATLAB R2026a,';...
'Image Processing Toolbox 11.2,';...
'Deep Learning Toolbox 14.2,';...
'Statistics and Machine Learning Toolbox 12.1, or later versions.';...
```
**Replace with**
```matlab
'MATLAB R2026b with:';...
'Image Processing Toolbox,';...
'Computer Vision Toolbox,';...
'Deep Learning Toolbox,';...
'Statistics and Machine Learning Toolbox.';...
```

**F12b.**

<!-- edit file=CometAnalyser_GUI_App id=F12b -->
**Find**
```matlab
'In no event shall <copyright holder> be liable for any direct, indirect, incidental, special, exemplary, ',...
```
**Replace with**
```matlab
'In no event shall the copyright holders be liable for any direct, indirect, incidental, special, exemplary, ',...
```

---

# Fixes: Class Browser (`functions/classBrowser.mlapp`)

## B1. Remove several comets at once

Today: the first comet is removed, then an error. Reason: the list of selected comets is cleared
inside the loop, and the numbers shift after each removal. A comet you selected and then
un-selected also breaks it.

Where: `RemoveCometButtonPushed`, **whole body**.

<!-- edit file=classBrowser id=B1 mode=body function=RemoveCometButtonPushed -->
**Replace with**
```matlab
if isfield(app.selectedObjects,'CellNumber') && ~isempty(app.selectedObjects)
    className = app.ClassesListBox.Value;
    selected = [app.selectedObjects.CellNumber];
    selected = selected(selected > 0); % 0 = was un-selected again
    members = app.mainApp.comet_handles.Classes.(className).Members(selected);
    while numel(app.mainApp.axes1.Children) > 1
        delete(app.mainApp.axes1.Children(1))
    end
    app.Panel.Enable = 'off';
    imageShown = app.mainApp.comet_handles.IndImgShown;
    for i = 1:numel(members)
        app.mainApp.selectedComet.className = className;
        app.mainApp.selectedComet.param = members(i);
        % removeComet looks for the comet on the image that is shown
        app.mainApp.comet_handles.IndImgShown = find(strcmp(members(i).ImName, app.mainApp.comet_handles.ImgsNames));
        [bool, warnString] = removeComet(app.mainApp);
        if bool == 0
            app.mainApp.appTextDlg(warnString, 'Message', 'error')
        end
    end
    app.mainApp.comet_handles.IndImgShown = imageShown;
    recalcCatalog(app, app.isStart)
    refreshCatalogPlot(app)
    app.Panel.Enable = 'on';
    app.mainApp.selectedComet = [];
    scroll(app.ClassMembersPanel,'top')
    app.mainApp.axes1.Children.CData = composeImage(app.mainApp.comet_handles.Imgs_Stretched(:,:,:,imageShown));
end
```

This also fixes a second bug: a comet on another image than the one shown could not be removed,
or the wrong list entry was removed (same ID on both images).

Check: select 3 comets with Ctrl+click, from different images. Remove. All 3 must be gone, others stay.

## B2. Rename Class: Cancel

Where: `RenameClassButtonPushed`.

<!-- edit file=classBrowser id=B2 -->
**Find**
```matlab
newClassName = setdiff(app.mainApp.pop_class.Items,app.ClassesListBox.Items);
```
**Replace with**
```matlab
newClassName = setdiff(app.mainApp.pop_class.Items,app.ClassesListBox.Items);
if isempty(newClassName)
    return % cancelled
end
```

## B3. Deleting class `A` also hides `AB`

Where: `removeClassFromCatalog`. `contains` also matches parts of names.

<!-- edit file=classBrowser id=B3 -->
**Find**
```matlab
idx = contains(app.classCatalog(:,1), className);
```
**Replace with**
```matlab
idx = strcmp(app.classCatalog(:,1), className);
```

Check: classes `Low` and `LowMid`, browser open, delete `Low` in the main window. `LowMid` must stay in the list.

---

# Clean-up (same behaviour, less code)

## C1. The 18 threshold and dilation callbacks

All of them are copies of the same 40 to 50 lines. Two new functions replace them:
[applyRoiParameter.m](applyRoiParameter.m) and [refreshRoiSegmentation.m](refreshRoiSegmentation.m).

**First move these two files from `docs/app_edits/` to `functions/`** (else the binary will not find them). The checkbox (F9) is separate.
You can do one callback first, try it, then the rest. For each: **whole body** becomes one line.

<!-- edit file=CometAnalyser_GUI_App id=C1 mode=bodies -->
| Callback | New body |
|---|---|
| `but_th_less_Callback` | `applyRoiParameter(app, 'CometThreshold', 'less')` |
| `but_th_plus_Callback` | `applyRoiParameter(app, 'CometThreshold', 'plus')` |
| `text_Threshold_Callback` | `applyRoiParameter(app, 'CometThreshold', 'reset')` |
| `slider_comet_threshold_Callback` | `applyRoiParameter(app, 'CometThreshold', 'slider')` |
| `but_di_less_Callback` | `applyRoiParameter(app, 'CometDilation', 'less')` |
| `but_di_plus_Callback` | `applyRoiParameter(app, 'CometDilation', 'plus')` |
| `text_Dilation_Callback` | `applyRoiParameter(app, 'CometDilation', 'reset')` |
| `slider_comet_Dilation_Callback` | `applyRoiParameter(app, 'CometDilation', 'slider')` |
| `but_thHead_less_Callback` | `applyRoiParameter(app, 'HeadThreshold', 'less')` |
| `but_thHead_plus_Callback` | `applyRoiParameter(app, 'HeadThreshold', 'plus')` |
| `text_ThresholdHead_Callback` | `applyRoiParameter(app, 'HeadThreshold', 'reset')` |
| `slider_head_threshold_Callback` | `applyRoiParameter(app, 'HeadThreshold', 'slider')` |
| `but_diHead_less_Callback` | `applyRoiParameter(app, 'HeadDilation', 'less')` |
| `but_diHead_plus_Callback` | `applyRoiParameter(app, 'HeadDilation', 'plus')` |
| `text_DilationHead_Callback` | `applyRoiParameter(app, 'HeadDilation', 'reset')` |
| `slider_head_Dilation_Callback` | `applyRoiParameter(app, 'HeadDilation', 'slider')` |

The two dropdowns have two lines more:

<!-- edit file=CometAnalyser_GUI_App id=C1p mode=body function=pop_threshold_Callback -->
**`pop_threshold_Callback`, whole body: replace with**
```matlab
%1 = Otsu, 2 = Triangle, 3 = Average Otsu and Triangle
app.comet_handles.flag_ThresholdMode = find(strcmp(app.pop_threshold.Items, app.pop_threshold.Value));
if app.comet_handles.ROIshown == 1
    refreshRoiSegmentation(app, 'both')
end
```

<!-- edit file=CometAnalyser_GUI_App id=C1h mode=body function=pop_thresholdHead_Callback -->
**`pop_thresholdHead_Callback`, whole body: replace with**
```matlab
%1 = Otsu, 2 = Triangle, 3 = Average Otsu and Triangle
app.comet_handles.flag_ThresholdHeadMode = find(strcmp(app.pop_thresholdHead.Items, app.pop_thresholdHead.Value));
if app.comet_handles.ROIshown == 1
    refreshRoiSegmentation(app, 'both')
end
```

Check: select a comet, press each button once, move each slider, change both dropdowns.

## C2. One function for both "Open" menus

**C2a.** `Menu_File_OpenF_Callback`, whole body:

<!-- edit file=CometAnalyser_GUI_App id=C2a mode=body function=Menu_File_OpenF_Callback -->
```matlab
openImages(app, 1)
```

**C2b.** `Menu_File_OpenS_Callback`, whole body:

<!-- edit file=CometAnalyser_GUI_App id=C2b mode=body function=Menu_File_OpenS_Callback -->
```matlab
openImages(app, 0)
```

**C2c.** New private function. Put it right before `resetComponents`
(or: Code Browser, Functions, +, Private function).

<!-- edit file=CometAnalyser_GUI_App id=C2c -->
**Find**
```matlab
function resetComponents(app)
```
**Replace with**
```matlab
function openImages(app, isFluorescent)
    if ~isempty(app.comet_handles.Imgs_Ori)
        answer1 = questdlg("Unsaved changes will be lost. Would you like to continue?", "Load new images", "Open new images", "Cancel", "Open new images");
        if ~strcmp(answer1,"Open new images")
            return
        end
        reset_Comet_Handles(app)
        resetComponents(app)
    end
    app.comet_handles.FluorescenceImages = isFluorescent;
    if openImageFolder(app) == 0
        reset_Comet_Handles(app)
        resetComponents(app)
    end
end

function resetComponents(app)
```

---

# Not worth doing now

| Plan stage | What | Why I would wait |
|---|---|---|
| S6 | Move Export Measurements code out of the app | Big paste, nothing new for users. F8 fixes the crash. |
| S7 | Move classification code out of the app | Same. F4, F5, F6 and F10 fix the real problems. |
| S8b | Move save/load code out of the app | Risk for old project files. F3 fixes the real problem. |
| S10 | Loosen the ties between the small windows and the main app | All 5 `.mlapp` files change, no gain for users. |

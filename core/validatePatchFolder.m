function [imgDir, mskDir, numPatches, message] = validatePatchFolder(patchPath, forGui)
%VALIDATEPATCHFOLDER Check a patch dataset before training on it.
%
%   [imgDir, mskDir, numPatches, message] = validatePatchFolder(patchPath,
%   forGui) checks that patchPath holds Images/*.tif and Masks/*.png, the
%   same number of each and at least 6. message is {} when it does,
%   otherwise a cell column of char rows for the caller to show.
%
%   forGui = true is trainSemanticSegmentationModel: the messages end with a
%   hint for the user, and "fewer than 6" is reported before "counts differ".
%   forGui = false is trainSemanticSegmentationModelExpert: no hints, and
%   the two checks run in the other order. Both are kept as they were.
%
%   See also preprocessPatchDataset.

imgDir = fullfile(patchPath, 'Images');
mskDir = fullfile(patchPath, 'Masks');
numPatches = 0;

if ~exist(imgDir, 'dir') || ~exist(mskDir, 'dir')
    message = withHint({'Patch folder structure invalid.'; ...
                        'Expected Images/ and Masks/ subfolders.'}, forGui, ...
                       'Please run preprocessPatchDataset first.');
    return
end

numPatches = numel(dir(fullfile(imgDir, '*.tif')));
numMasks   = numel(dir(fullfile(mskDir, '*.png')));

if numPatches == 0
    message = withHint({'No .tif patch files found in Images/.'}, forGui, ...
                       'Please run preprocessPatchDataset first.');
    return
end

tooFew = {};
if numPatches < 6
    tooFew = withHint({'Not enough patches for training (minimum 6).'}, forGui, ...
                      'Please annotate more images and re-run preprocessPatchDataset.');
end
mismatch = {};
if numPatches ~= numMasks
    mismatch = {sprintf('Image/mask count mismatch: %d images, %d masks.', ...
                numPatches, numMasks)};
end

if forGui
    message = firstProblem(tooFew, mismatch);
else
    message = firstProblem(mismatch, tooFew);
end
end

% -------------------------------------------------------------------------
function message = withHint(message, forGui, hint)
if forGui
    message = [message; {hint}];
end
end

% -------------------------------------------------------------------------
function message = firstProblem(a, b)
message = a;
if isempty(message)
    message = b;
end
end

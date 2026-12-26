% PREPROCESS_SCRIPT Build a patch training set from an annotation dataset.
%
% Developer script, not reachable from the GUI or the compiled binary.
% Run it from the repository root.
%
% Set `input_path` in the workspace before running to use another dataset;
% otherwise it defaults to the folder the script always used, resolved
% relative to this file instead of a hard-coded C:\ path.
% The sample datasets now live under the git-ignored images folder, e.g.
%   images\SampleImages02_SilverStanined\SampleImages02_SilverStanined\2026_SegmentationModel
% so point `input_path` there (or at your own dataset) before running.

opts.patchSize       = [512 512];
opts.patchesPerImage = 10;
opts.foregroundProb  = 0.5;
opts.rngSeed         = 42;
opts.verbose         = true;

% The default goes into dataset_path, never into input_path. If it did, it
% would stay in the workspace and steer the next run.
if exist('input_path', 'var') && ~isempty(input_path)
    dataset_path = input_path;
else
    repo_root = fileparts(fileparts(mfilename('fullpath')));
    % dataset_path = fullfile(repo_root, 'SampleImages01_Fluorescent', 'SampleImages01_Fluorescent', 'SegmentationModel');
    dataset_path = fullfile(repo_root, 'SampleImages02_SilverStanined', 'SampleImages02_SilverStanined', 'SegmentationModel');
end

oldTrainingDataTransform(fullfile(dataset_path,'TrainingSet'), fullfile(dataset_path,'TrainingSet_new'))
preprocessPatchDataset(fullfile(dataset_path,'TrainingSet_new'),        fullfile(dataset_path,'TrainingSet_new_patches'),    opts);

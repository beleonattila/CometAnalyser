% RUN_EXPERT_TRAINING k-fold expert training with selective weight averaging.
%
% Developer script, not reachable from the GUI or the compiled binary.
% Run it from the repository root.
%
% Set any of these in the workspace before running to override the defaults:
%   dataset_root       folder that holds TrainingSet_new_patches and receives run_*
%   continue_from_run  previous run folder to warm-start from, '' for a fresh start
% Otherwise the defaults below reproduce exactly what the script used to do,
% resolved relative to this file instead of a hard-coded C:\ path.
% The sample datasets now live under the git-ignored images folder, e.g.
%   images\SampleImages02_SilverStanined\SampleImages02_SilverStanined\2026_SegmentationModel
% so point `dataset_root` there (or at your own dataset) before running.

%% PATHS
% The defaults go straight into opts, never into the override variables. If
% they did, they would stay in the workspace and steer the next run.
if exist('dataset_root', 'var') && ~isempty(dataset_root)
    opts.outputPath      = dataset_root;
else
    opts.outputPath      = fullfile(fileparts(fileparts(mfilename('fullpath'))), ...
        'SampleImages02_SilverStanined', 'SampleImages02_SilverStanined', 'SegmentationModel');
end
opts.patchPath           = fullfile(opts.outputPath, 'TrainingSet_new_patches');
opts.preTrainedModelPath = '';    % reserved for future warm-start; unused in k-fold expert training

%% ARCHITECTURE
opts.encoderDepth        = 4;
opts.patchSize           = [512 512];

%% TRAINING
opts.maxEpochs           = 6;
opts.initialLR           = 1e-4;
opts.continueLR          = 1e-5;    % LR when resuming from existing model
opts.l2Reg               = 1e-4;
opts.miniBatchSize       = 8;
opts.diceWeight          = 0.7;
opts.ceWeight            = 0.3;
opts.gradientThresh      = 1.0;
opts.rngSeed             = 428;
opts.testFraction        = 0.15;
opts.validationPatience  = 6;
opts.averagingThreshold  = 0.05;    % selective weight averaging threshold
if exist('continue_from_run', 'var')
    opts.continueFromRun = continue_from_run;
else
    % path to a previous run, '' = fresh start
    opts.continueFromRun = fullfile(opts.outputPath, 'run_20260503_235055');
end

% Use warmup only for fresh training, not continuation
if ~isempty(opts.continueFromRun)
    opts.useWarmup = false;
else
    opts.useWarmup = true;
end

%% AUGMENTATION                       % Default values
augOpts.xTrans           = [-30 30];  % [-30 30]
augOpts.yTrans           = [-30 30];  % [-30 30]
augOpts.rotVector        = [-90 90];  % [-90 90]
augOpts.scaleVector      = [0.8 1.2]; % [0.8 1.2]
augOpts.intensityRange   = [0.9 1.1]; % [0.7 1.5]
augOpts.gammaRange       = [0.9 1.1]; % [0.7 1.3]
augOpts.maxNoiseStd      = 0;    % set to 0 to disable - 0.02
augOpts.maxBlurSigma     = 0;     % set to 0 to disable - 1.5
augOpts.vignetteStrength = 0;     % set to 0 to disable - 0.3
augOpts.doFlip           = true;

opts.augParams = augOpts;

[bool, msg] = trainSemanticSegmentationModelExpert( ...
    opts.patchPath, ...
    opts.outputPath, ...
    opts);

% Save complete opts (including augParams) to the run directory.
% The training function creates the run dir internally, so we find it
% by picking the most recently modified run_* directory.
d = dir(fullfile(opts.outputPath, 'run_*'));
d = d([d.isdir]);
if ~isempty(d)
    [~, newest] = max([d.datenum]);
    runDir = fullfile(opts.outputPath, d(newest).name);
    save(fullfile(runDir, 'run_opts.mat'), 'opts');
    fprintf('Run parameters saved: %s\n', fullfile(runDir, 'run_opts.mat'));
end

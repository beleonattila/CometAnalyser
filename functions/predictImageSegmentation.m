function [bool, message] = predictImageSegmentation(app, method)
% AUTHOR: Attila Beleon (E-mail: beleonattila@gmail.com)
% DATE: April 26, 2021
% Updated: May 01, 2026
% NAME: predictImageSegmentation (version 2.0)
%
% Automatic segmentation using pre-trained U-Net with sliding window
% inference, followed by morphological post-processing.
%
% If the four comet and head adjustments (threshold offset and dilation) are
% all zero, the masks of the network are used as they are. Only objects below
% the minimum size are removed. Otherwise:
%
% Post-processing reuses segmentComet and segmentHead for consistency
% with the manual segmentation pipeline.
%
% INPUT:
%   app     App handles
%   method  'single' — segment current image only
%           'multi'  — segment all unannotated images
%
% OUTPUT:
%   bool    1 on success, 0 on failure
%   message Cell array of status/error messages

bool    = 0;
message = [];

% -------------------------------------------------------------------------
% Validate model path
% -------------------------------------------------------------------------
[folderName, ~, ext] = fileparts(app.comet_handles.segmentationOptions.modelPath);
if ~isfolder(folderName) || ~strcmp(ext, '.mat')
    message = {'Invalid segmentation model.'; ...
               'Please select a valid .mat model file, then try again.'};
    return
end

% -------------------------------------------------------------------------
% Load model
% -------------------------------------------------------------------------
[net, classNames, patchSize, message] = openModel( ...
    app.comet_handles.segmentationOptions.modelPath);
if ~isempty(message)
    return
end

% -------------------------------------------------------------------------
% Detect execution environment
% -------------------------------------------------------------------------
useGPU = gpuWanted(app.comet_handles.segmentationOptions.ExecutionEnvironment);

% -------------------------------------------------------------------------
% Determine which images to segment
% -------------------------------------------------------------------------
idx = selectUnannotatedImages(app.comet_handles.Imgs_Stretched, ...
    app.comet_handles.NumImages, method, app.comet_handles.IndImgShown);

if ~any(idx)
    if strcmp(method, 'single')
        message = {'The current image already contains annotations.'; ...
                   'Automatic segmentation only runs on unannotated images.'};
    else
        message = {'No unannotated images found.'; ...
                   'Automatic segmentation only runs on images without existing annotation.'};
    end
    return
end

% -------------------------------------------------------------------------
% Build post-processing params from app settings
% -------------------------------------------------------------------------
postParams = postProcessingParams(app.comet_handles);

% All four comet and head adjustments at zero: keep the masks of the network.
% The threshold modes play no role then.
useOriginalMasks = ~any([postParams.CometThAddFactor, postParams.CometDiskDilation, ...
    postParams.HeadThAddFactor, postParams.HeadDiskDilation]);

% -------------------------------------------------------------------------
% Segment images
% -------------------------------------------------------------------------
stride        = patchSize / 2;
idx2          = find(idx);
numIm2Segment = numel(idx2);
failedImages  = [];

wb = waitbar(0, 'Segmentation in progress. Please wait...');

for i = 1:numIm2Segment
    imgIdx = idx2(i);

    try
        % Load and normalize image to single [0,1]
        I = im2single(app.comet_handles.Imgs_Stretched(:,:,1,imgIdx));

        % U-Net sliding window prediction
        C = semanticsegPatch(I, net, classNames, patchSize, stride, useGPU);
        clear I

        % Convert categorical to uint8 class indices
        % Head=1, Tail=2, Background=3
        C8 = uint8(C);
        clear C

        % Original uint8 image for watershed and segmentComet/segmentHead
        Img = app.comet_handles.Imgs_Stretched(:,:,1,imgIdx);

        if useOriginalMasks
            [segmentedComet, segmentedHead] = originalNetworkMasks(C8, postParams.minObjectSize);
        else
            % Post-processing: cleanup + watershed + per-object segmentation
            [segmentedComet, segmentedHead] = postProcessSegmentation(C8, Img, postParams);
        end
        clear C8

        % Write results to app
        app.comet_handles.Imgs_Stretched(:,:,2,imgIdx) = segmentedComet;
        app.comet_handles.Imgs_Stretched(:,:,3,imgIdx) = segmentedHead;

    catch
        failedImages(end+1) = imgIdx;
    end

    if ishandle(wb)
        waitbar(i/numIm2Segment, wb, ...
            sprintf('Segmentation in progress. Please wait...\n%d / %d', ...
                    i, numIm2Segment));
    end
end

if ishandle(wb), close(wb); end

message = segmentationSummary(numIm2Segment, failedImages);
bool = 1;
end

% -------------------------------------------------------------------------
function [net, classNames, patchSize, message] = openModel(modelPath)
% Load the network behind a "please wait" box. message is [] on success.
net        = [];
classNames = [];
patchSize  = [];
message    = [];

try
    dlgHandle = msgbox('Loading the model, please wait...', 'Loading', 'help');

    % Memory check (Windows only)
    if ispc
        sysMem        = memory;
        modelFileInfo = dir(modelPath);
        if sysMem.MaxPossibleArrayBytes < modelFileInfo.bytes
            if ishandle(dlgHandle), close(dlgHandle); end
            message = {'Not enough memory to load the segmentation model.'};
            return
        end
    end

    [net, modelInfo, loadMessage] = loadSegmentationModel( ...
        modelPath, RequireMetadata=true);

    % The loader reports a missing network or missing classNames/patchSize
    % metadata with the same message text as before; an unreadable file
    % still raises and is handled by the catch below.
    if ~isempty(loadMessage)
        if ishandle(dlgHandle), close(dlgHandle); end
        message = loadMessage;
        return
    end

    classNames = modelInfo.classNames;
    patchSize  = modelInfo.patchSize;

catch me
    if ishandle(dlgHandle), close(dlgHandle); end
    message = {me.message; ''; ...
               'Please select a valid model in Segmentation Options.'};
    return
end

if ishandle(dlgHandle), close(dlgHandle); end
end

% -------------------------------------------------------------------------
function useGPU = gpuWanted(env)
% True when the chosen environment allows a GPU and MATLAB supports the one present.
useGPU = false;
if strcmp(env, 'auto') || strcmp(env, 'gpu') || strcmp(env, 'multi-gpu')
    try
        g = gpuDevice;
        useGPU = g.DeviceSupported;
    catch
        % No compatible GPU available — fall back to CPU silently
    end
end
end

% -------------------------------------------------------------------------
function postParams = postProcessingParams(comet_handles)
% The GUI settings under the field names postProcessSegmentation expects.
postParams.minObjectSize          = comet_handles.segmentationOptions.minObjectSize;
postParams.closingRadius          = comet_handles.segmentationOptions.closingRadius;
postParams.CometThAddFactor       = comet_handles.CometThAddFactor;
postParams.CometDiskDilation      = comet_handles.CometSizeDiskDilation;
postParams.HeadThAddFactor        = comet_handles.HeadThAddFactor;
postParams.HeadDiskDilation       = comet_handles.HeadSizeDiskDilation;
postParams.flag_ThresholdMode     = comet_handles.flag_ThresholdMode;
postParams.flag_ThresholdHeadMode = comet_handles.flag_ThresholdHeadMode;
end
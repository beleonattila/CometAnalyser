function [bool, message] = autoSegmentClassical(app, method)
% AUTHOR: Attila Beleon
% DATE: May 01, 2026
% Updated: May 2026
% NAME: autoSegmentClassical (version 1.1)
%
% Classical automatic segmentation pipeline — no deep learning required.
%
% Pipeline:
%   1. Threshold full image using user-defined params
%   2. bwlabel to find candidate objects
%   3. Compute adaptive ROI size from current image object distribution
%   4. Filter by minimum object size
%   5. For each centroid, extract adaptive ROI and run segmentComet()
%      If mask touches ROI border → expand ROI × 1.5 and retry
%   6. Run segmentHead() on each accepted comet mask
%   7. Write results to Imgs_Stretched

bool    = 0;
message = [];

% -------------------------------------------------------------------------
% Determine which images to segment
% -------------------------------------------------------------------------
idx = selectUnannotatedImages(app.comet_handles.Imgs_Stretched, ...
    app.comet_handles.NumImages, method, app.comet_handles.IndImgShown);

if ~any(idx)
    if strcmp(method, 'single')
        message = {'The current image already contains annotations.'; ...
                   'Auto segmentation only runs on unannotated images.'};
    else
        message = {'No unannotated images found.'};
    end
    return
end

% -------------------------------------------------------------------------
% Read segmentation params from app settings
% -------------------------------------------------------------------------
params.flag_ThresholdMode     = app.comet_handles.flag_ThresholdMode;
params.flag_ThresholdHeadMode = app.comet_handles.flag_ThresholdHeadMode;
params.CometThAddFactor       = app.comet_handles.CometThAddFactor;
params.CometDiskDilation      = app.comet_handles.CometSizeDiskDilation;
params.HeadThAddFactor        = app.comet_handles.HeadThAddFactor;
params.HeadDiskDilation       = app.comet_handles.HeadSizeDiskDilation;
minObjectSize = app.comet_handles.segmentationOptions.minObjectSize;

% -------------------------------------------------------------------------
% Segment images
% -------------------------------------------------------------------------
idx2          = find(idx);
numIm2Segment = numel(idx2);
failedImages  = [];
wb = waitbar(0, 'Classical segmentation in progress. Please wait...');

for i = 1:numIm2Segment
    imgIdx = idx2(i);

    try
        % Load and filter image
        Img         = app.comet_handles.Imgs_Stretched(:,:,1,imgIdx);
        ImgFiltered = medfilt2(Img, [5 5], 'symmetric');
        ImgFiltered = imgaussfilt(ImgFiltered, 1);

        H_img = size(Img, 1);
        W_img = size(Img, 2);

        % --- Step 1: Threshold full image ---
        ImgFlat = ImgFiltered(:);

        % 1=Otsu, 2=Triangle, else the average of the two.
        thresh = computeAutoThreshold(ImgFlat, params.flag_ThresholdMode);

        BinThresh = thresh * 255 + params.CometThAddFactor;
        BinThresh = max(0, min(255, BinThresh));
        thresh    = BinThresh / 255;
        BWfull    = imbinarize(ImgFiltered, thresh);

        % --- Step 2: Label connected objects ---
        [labeled, numBlobs] = bwlabel(BWfull, 4);

        if numBlobs == 0
            continue
        end

        % --- Step 3: Compute adaptive ROI size from this image ---
        % Use blob size distribution — median is robust to merged touching comets
        % Get oriented bounding box from blob properties
        props = regionprops(labeled, 'Area', 'Centroid', ...
                    'MajorAxisLength', 'MinorAxisLength', 'Orientation');
        
        areas    = [props.Area];

        % Filter to valid blobs only (above minimum size)
        validMask = areas >= minObjectSize;
        validIdx  = find(validMask);

        if isempty(validIdx)
            continue
        end

        validAreas = areas(validMask);

        % Median equivalent diameter → base ROI with 50% padding
        medianArea    = median(validAreas);
        medianDiam    = 2 * sqrt(medianArea / pi);
        baseROIsize   = round(medianDiam * 1.5);

        % Minimum ROI: must be at least 3× the side length of the
        % smallest valid object — ensures the smallest comet fits
        minObjSide    = sqrt(min(validAreas));
        minROIsize    = round(minObjSide * 3);

        % Clamp: minROIsize ≤ baseROIsize ≤ half the image short side
        maxROIsize    = round(min(H_img, W_img) * 0.75);
        baseROIsize   = max(minROIsize, min(baseROIsize, maxROIsize));


        % --- Step 4-5: Per-object adaptive ROI segmentation ---
        boxes = zeros(numel(validIdx), 4);
        for j = 1:numel(validIdx)
            boxes(j, :) = adaptiveRoi(props(validIdx(j)), minROIsize, H_img, W_img);
        end
        [segmentedComet, segmentedHead] = segmentLabeledObjects( ...
            ImgFiltered, labeled, validIdx, boxes, params);

        % Write results to app
        app.comet_handles.Imgs_Stretched(:,:,2,imgIdx) = segmentedComet;
        app.comet_handles.Imgs_Stretched(:,:,3,imgIdx) = segmentedHead;

    catch
        failedImages(end+1) = imgIdx;
    end

    if ishandle(wb)
        waitbar(i/numIm2Segment, wb, ...
            sprintf('Classical segmentation in progress...\n%d / %d', ...
                    i, numIm2Segment));
    end
end

if ishandle(wb), close(wb); end

message = segmentationSummary(numIm2Segment, failedImages);
bool = 1;
end

% -------------------------------------------------------------------------
function box = adaptiveRoi(prop, minROIsize, H_img, W_img)
% ROI [r1 r2 c1 c2] around one blob, sized by its oriented extent.
% MajorAxisLength covers the full comet length (head + tail),
% MinorAxisLength covers the width.
cr       = round(prop.Centroid(2));      % Centroid is [col, row]
cc       = round(prop.Centroid(1));
majorLen = prop.MajorAxisLength;
minorLen = prop.MinorAxisLength;

% Padding: twice the major axis or minROIsize, whichever is larger
pad = max(round(majorLen * 2), minROIsize);

% Major axis unit vector projected onto row/col
orientRad    = deg2rad(prop.Orientation);
majorUnitCol =  cos(orientRad);
majorUnitRow = -sin(orientRad);          % negative: image y is flipped

% Half-extents along the major and minor axes, with padding
halfMajor = round(majorLen/2) + pad;
halfMinor = round(minorLen/2) + pad;

% The minor axis contributes perpendicular to the major one
halfRow = round(abs(halfMajor * majorUnitRow) + abs(halfMinor * majorUnitCol));
halfCol = round(abs(halfMajor * majorUnitCol) + abs(halfMinor * majorUnitRow));

box = [max(1, cr - halfRow), min(H_img, cr + halfRow), ...
       max(1, cc - halfCol), min(W_img, cc + halfCol)];
end
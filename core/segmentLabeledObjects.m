function [segmentedComet, segmentedHead] = segmentLabeledObjects(ImgFiltered, labeled, objectIDs, boxes, params)
%SEGMENTLABELEDOBJECTS Run segmentComet and segmentHead on each object.
%
%   [segmentedComet, segmentedHead] = segmentLabeledObjects(ImgFiltered,
%   labeled, objectIDs, boxes, params) returns two uint8 masks with the size
%   of `labeled`: 255 on comet / head pixels, 0 elsewhere.
%
%     ImgFiltered   uint8 [H x W], already median + gauss filtered
%     labeled       label image from bwlabel
%     objectIDs     labels to process, in this order (later objects overwrite)
%     boxes         one row [r1 r2 c1 c2] per entry of objectIDs, inside the
%                   image. The two callers size this ROI differently, which
%                   changes the threshold, so the box is an input.
%     params        struct with CometThAddFactor, CometDiskDilation,
%                   flag_ThresholdMode, HeadThAddFactor, HeadDiskDilation and
%                   flag_ThresholdHeadMode
%
%   Errors of segmentComet / segmentHead are not caught here. The callers
%   then drop the whole image, as they always did.
%
%   See also autoSegmentClassical, postProcessSegmentation, segmentComet,
%   segmentHead.

segmentedComet = zeros(size(labeled), 'uint8');
segmentedHead  = zeros(size(labeled), 'uint8');

for k = 1:numel(objectIDs)
    rows = boxes(k, 1):boxes(k, 2);
    cols = boxes(k, 3):boxes(k, 4);

    ROIimg  = ImgFiltered(rows, cols);
    ROIsegm = uint8(labeled(rows, cols) == objectIDs(k));
    if ~any(ROIsegm(:))
        continue
    end

    MaskComet = segmentComet(ROIimg, ROIsegm, ...
        params.CometThAddFactor, params.CometDiskDilation, params.flag_ThresholdMode);
    if ~any(MaskComet(:))
        continue
    end

    MaskHead = segmentHead(ROIimg, MaskComet, ...
        params.HeadThAddFactor, params.HeadDiskDilation, params.flag_ThresholdHeadMode);

    segmentedComet(rows, cols) = paint(segmentedComet(rows, cols), MaskComet);
    if ~isempty(MaskHead)
        segmentedHead(rows, cols) = paint(segmentedHead(rows, cols), MaskHead);
    end
end
end

% -------------------------------------------------------------------------
function roi = paint(roi, mask)
roi(mask > 0) = 255;
end

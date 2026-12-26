function refreshRoiSegmentation(app, part)
%REFRESHROISEGMENTATION Segment the comet in the scope again and show it.
%
%   part: 'comet' - new comet mask, stored head mask is kept
%         'head'  - new head mask, stored comet mask is kept
%         'both'  - new comet and head masks
%
%   Reads the ROI and the segmentation settings from app.comet_handles,
%   writes MaskComet and MaskHead back, and updates app.scope.

ch = app.comet_handles;
type = ch.flag_CurrentCometType; % 1 = no tail, 2 = no head, 3 = tail and head
freehand = ch.flag_CometFitFreehand == 1;

MaskComet = ch.MaskComet;
MaskHead = ch.MaskHead;
if strcmp(part, 'both')
    MaskHead = [];
end

if ~strcmp(part, 'head')
    if freehand
        MaskComet = segmentComet(ch.ROIoriFiltered, ch.ROIsegm, 0, 0, 0);
    else
        MaskComet = segmentComet(ch.ROIoriFiltered, ch.ROIsegm, ...
            ch.CometThAddFactor, ch.CometSizeDiskDilation, ch.flag_ThresholdMode);
    end
    if type == 1
        MaskHead = MaskComet;
    end
end
if type == 3 && ~strcmp(part, 'comet')
    MaskHead = segmentHead(ch.ROIoriFiltered, MaskComet, ...
        ch.HeadThAddFactor, ch.HeadSizeDiskDilation, ch.flag_ThresholdHeadMode);
end

% Perfect fit: nothing outside the hand-drawn line.
if freehand
    if ~isempty(MaskHead)
        MaskHead(ch.ROIsegm == 0) = 0;
    end
    if ~isempty(MaskComet)
        MaskComet(ch.ROIsegm == 0) = 0;
    end
end

app.scope.ImageSource = uint8(falseColorsComet(ch.ROIori, ...
    logical(MaskHead), logical(MaskComet), type));
app.comet_handles.MaskComet = MaskComet;
app.comet_handles.MaskHead = MaskHead;
end

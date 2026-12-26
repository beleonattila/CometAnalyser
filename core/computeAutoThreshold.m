function BWthreshold = computeAutoThreshold(pixelValues, flag_ThresholdMode)
%COMPUTEAUTOTHRESHOLD Automatic grey threshold of a set of pixel values.
%
%   BWthreshold = computeAutoThreshold(pixelValues, flag_ThresholdMode)
%   returns a threshold in [0, 1], ready for imbinarize.
%
%     flag_ThresholdMode = 1   Otsu (graythresh)
%     flag_ThresholdMode = 2   Triangle (HistoTriangleThreshold)
%     anything else            the average of the two
%
%   `pixelValues` is the vector the caller wants thresholded: the whole ROI
%   (segmentComet: Img(:)), only the comet pixels (segmentHead:
%   Img(MaskComet>0)) or the filtered image (autoSegmentClassical:
%   ImgFiltered(:)). The three used to carry their own copy of this
%   if/elseif chain; this is that chain, unchanged.
%
%   NOT part of this function, on purpose:
%     * "fit freehand" (mode 0). Only segmentComet has it, and only
%       segmentComet treats 0 as "threshold 0"; segmentHead and
%       autoSegmentClassical fall into the average branch for mode 0.
%       Folding it in here would change two of the three callers.
%     * the additive factor and the clamp to [0, 255]. segmentComet and
%       segmentHead clamp with an if-chain, autoSegmentClassical with
%       max/min, and those two differ for a NaN threshold (MATLAB's min and
%       max skip NaN). Each caller keeps its own tail so this stage stays
%       bit-exact.
%
%   See also segmentComet, segmentHead, autoSegmentClassical,
%   HistoTriangleThreshold.

if flag_ThresholdMode == 1
    BWthreshold = graythresh(pixelValues);
elseif flag_ThresholdMode == 2
    BWthreshold = triangleThreshold(pixelValues);
else
    BWthresholdOtsu = graythresh(pixelValues);
    BWthresholdTriangle = triangleThreshold(pixelValues);
    BWthreshold = (BWthresholdOtsu + BWthresholdTriangle) / 2;
end
end

% -------------------------------------------------------------------------
function BWthreshold = triangleThreshold(pixelValues)
% The exact expression the three callers used, including the division by
% length(binLocations) rather than by 255.
[counts, binLocations] = imhist(pixelValues);
HistoCountVector = counts;
PeakRightOrLeft = 'Left';
TailRightOrLeft = 'Right';
version = 0;
BinThresh = HistoTriangleThreshold(HistoCountVector, PeakRightOrLeft, ...
    TailRightOrLeft, version);
BWthreshold = binLocations(BinThresh) / length(binLocations);
end

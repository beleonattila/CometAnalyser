function idx = selectUnannotatedImages(Imgs_Stretched, numImages, method, indImgShown)
%SELECTUNANNOTATEDIMAGES Images an automatic segmentation may write to.
%
%   idx = selectUnannotatedImages(Imgs_Stretched, numImages, method,
%   indImgShown) returns a numImages-by-1 logical vector. An image counts as
%   unannotated when its comet-ID layer (channel 2) is all zero.
%
%     method 'single'   only the shown image is considered
%     method 'multi'    every image is considered
%     anything else     nothing is selected
%
%   Used by autoSegmentClassical and predictImageSegmentation. The "nothing
%   to do" messages differ between the two, so they stay in the callers.
%
%   See also autoSegmentClassical, predictImageSegmentation,
%   segmentationSummary.

idx = false(numImages, 1);

if strcmp(method, 'single')
    idx(indImgShown) = isUnannotated(Imgs_Stretched, indImgShown);
elseif strcmp(method, 'multi')
    for i = 1:numImages
        idx(i) = isUnannotated(Imgs_Stretched, i);
    end
end
end

% -------------------------------------------------------------------------
function tf = isUnannotated(Imgs_Stretched, i)
tf = ~any(Imgs_Stretched(:,:,2,i), 'all');
end

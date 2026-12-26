function message = segmentationSummary(numProcessed, failedImages)
%SEGMENTATIONSUMMARY Closing message of an automatic segmentation run.
%
%   message = segmentationSummary(numProcessed, failedImages) returns the
%   cell array of char rows the GUI shows. failedImages holds the indices of
%   the images that raised an error, [] when there were none.
%
%   See also autoSegmentClassical, predictImageSegmentation.

message = {'Segmentation complete.'; ''; ...
           [num2str(numProcessed), ' image(s) processed.']};
if ~isempty(failedImages)
    failedList = strjoin(arrayfun(@num2str, failedImages, 'UniformOutput', false), ', ');
    message{end+1} = '';
    message{end+1} = ['WARNING: ' num2str(numel(failedImages)) ' image(s) failed (index): ' failedList];
end
end

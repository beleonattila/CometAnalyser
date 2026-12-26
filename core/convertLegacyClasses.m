function comet_handles = convertLegacyClasses(comet_handles, onProgress)
%CONVERTLEGACYCLASSES Turn pre-v1.0 class members into ID layers.
%
%   comet_handles = convertLegacyClasses(comet_handles, onProgress) rebuilds
%   channels 2 and 3 of Imgs_Stretched from the old Imgs_Composed stack and
%   gives every class member a cometID. Each member's object is found with
%   bwselect at the centre of its old thumbnailCoor box. A member without
%   an object there is deleted.
%
%   onProgress(fraction, i) is called before each member of class i.
%
%   See also classVersionControl, checkMissingValues4comet_handles.

classNames = fieldnames(comet_handles.Classes);
ImgsNames = comet_handles.ImgsNames;
comet_handles.Imgs_Stretched(:,:,2:3,:) = 0;
for i = 1:numel(classNames)
    name = classNames{i};
    n = size(comet_handles.Classes.(name).Members, 2);
    for j = n:-1:1
        onProgress((n-j)/n, i);
        member = comet_handles.Classes.(name).Members(j);
        imIdx = strcmp(ImgsNames, member.ImName);

        usedIDs = unique(comet_handles.Imgs_Stretched(:,:,2,imIdx));
        cometID = min(setdiff(1:255, usedIDs));
        [cometMask, headMask] = legacyMasks( ...
            comet_handles.Imgs_Composed(:,:,4,imIdx), ...
            comet_handles.Imgs_Composed(:,:,3,imIdx), ...
            member.thumbnailCoor, cometID, comet_handles.ImageSize);

        if any(cometMask, 'all') || any(headMask, 'all')
            comet_handles.Imgs_Stretched(:,:,2,imIdx) = comet_handles.Imgs_Stretched(:,:,2,imIdx) + cometMask;
            comet_handles.Imgs_Stretched(:,:,3,imIdx) = comet_handles.Imgs_Stretched(:,:,3,imIdx) + headMask;
            comet_handles.Classes.(name).Members(j).cometID = cometID;
            comet_handles.Classes.(name).Members(j).ImID = [];
            comet_handles.Classes.(name).Members(j).thumbnailCoor = [];
            comet_handles.Classes.(name).Members(j).mask = [];
        else
            comet_handles.Classes.(name).Members(j) = [];
        end
    end
end
end

% -------------------------------------------------------------------------
function [cometMask, headMask] = legacyMasks(cometLayer, headLayer, box, cometID, imageSize)
% uint8 masks holding cometID on the comet and on its head pixels.
x = round(mean(box(:,1)));
y = round(mean(box(:,2)));
selected = bwselect(logical(cometLayer), y, x, 4);
cometPixels = find(selected);
cometMask = uint8(selected) * cometID;

isHead = headLayer == 255;
headMask = zeros(imageSize);
headMask(cometPixels(isHead(cometPixels) == 1)) = cometID;
headMask = uint8(headMask);
end

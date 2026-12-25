function [object, toErase] = selectAutomaticObject(cometLayer, coor)
%SELECTAUTOMATICOBJECT The automatic (ID 255) comet at one position.
%
%   [object, toErase] = selectAutomaticObject(cometLayer, coor)
%
%     cometLayer  uint8 [H x W], comet IDs of one image
%     coor        [x y] position of a pixel of the comet
%
%     object      logical [H x W], the comet at coor. If coor is on a crumb,
%                 the biggest comet it touches.
%     toErase     logical [H x W], the comet and the crumbs around it: what
%                 has to go when the comet is removed
%
%   Both are empty masks if there is no automatic comet at coor.
%
%   See also labelAutomaticObjects, clickOnCometSelection, ROI_processing,
%   removeComet.

group = bwselect(cometLayer == 255, coor(1), coor(2), 8);

% Only the box around the group is labelled: a full image is slow. The box
% also covers coor, so it is never empty.
x = round(coor(1));
y = round(coor(2));
rows = min([find(any(group, 2)); y]):max([find(any(group, 2)); y]);
cols = min([find(any(group, 1)), x]):max([find(any(group, 1)), x]);
[labels, crumbs] = labelAutomaticObjects(group(rows, cols));

% The comet at the position, else the biggest one of the group. Outside every
% comet the group is empty and no candidate is left.
candidates = [labels(y - rows(1) + 1, x - cols(1) + 1); mode(labels(labels > 0))];
candidates = candidates(candidates > 0);

object  = false(size(group));
toErase = object;
object(rows, cols)  = ismember(labels, candidates(1:min(1, end)));
toErase(rows, cols) = object(rows, cols) | crumbs;
end

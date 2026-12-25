function [labels, crumbs] = labelAutomaticObjects(mask)
%LABELAUTOMATICOBJECTS Number the comets in an automatic segmentation mask.
%
%   [labels, crumbs] = labelAutomaticObjects(mask)
%
%     mask     logical [H x W], true on not yet classified comet pixels
%     labels   label image, 1..N. Pixels belong together when they share an
%              edge. Two objects that touch only at a corner are two comets.
%     crumbs   logical [H x W], small leftovers that are no comet: pieces
%              below 100 pixels that touch a bigger piece only at a corner.
%              They have label 0. A small object that stands alone is never
%              a crumb.
%
%   See also selectAutomaticObject, createUnclassifiedClassForGreens.

crumbLimit = 100;

pieces = bwlabel(mask, 4);
groups = bwlabel(mask, 8);
pixels = pieces > 0;
numPieces = max(pieces(:));
pieceOf = reshape(pieces(pixels), [], 1);     % columns, also for a 1-pixel mask

areas    = accumarray(pieceOf, 1, [numPieces 1]);
groupOf  = accumarray(pieceOf, reshape(groups(pixels), [], 1), [numPieces 1], @max);
largest  = accumarray(groupOf, areas, [max(groups(:)) 1], @max);
isObject = areas >= min(crumbLimit, largest(groupOf));

newLabel = [0; cumsum(isObject) .* isObject];
labels   = reshape(newLabel(pieces + 1), size(mask));
crumbs   = pixels & labels == 0;
end

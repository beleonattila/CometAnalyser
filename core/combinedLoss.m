function loss = combinedLoss(Y, T, dw, cw, minBatch)
%COMBINEDLOSS Dice + cross-entropy loss for the U-Net training.
%
%   loss = combinedLoss(Y, T, dw, cw, minBatch) returns
%   dw * Dice loss + cw * cross-entropy per pixel, for predictions Y and
%   one-hot targets T laid out as [H W classes batch].
%
%   minBatch is the smallest batch size the cross-entropy is divided by.
%   The two training functions differ here and keep their own value:
%     trainSemanticSegmentationModel          1, an empty batch divides by 1
%     trainSemanticSegmentationModelExpert    0, an empty batch gives NaN
%   For every non-empty batch the two are the same number.
%
%   See also trainnet, crossentropy.

epsilon = 1e-6;
Ys = stripdims(Y);
Ts = stripdims(T);

% Sum over the spatial dimensions [1 2]; keep class [3] and batch [4].
intersection = sum(Ys .* Ts, [1 2]);
denominator  = sum(Ys, [1 2]) + sum(Ts, [1 2]);
dicePerClass = 1 - (2 * intersection + epsilon) ./ (denominator + epsilon);
diceLossVal  = mean(dicePerClass, 'all');

% The format depends on whether there is a batch dimension.
if ndims(Ys) == 4
    dataFormat = 'SSCB';
else
    dataFormat = 'SSC';
end

ceSum  = crossentropy(Ys, Ts, 'DataFormat', dataFormat, 'Reduction', 'sum');
ceLoss = ceSum / (size(Ys,1) * size(Ys,2) * max(minBatch, size(Ys,4)));

loss = dw * diceLossVal + cw * ceLoss;
end

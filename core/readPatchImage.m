function img = readPatchImage(filename)
%READPATCHIMAGE Read one training patch as [H x W x 1] single in [0, 1].
%
%   ReadFcn of the image datastores in trainSemanticSegmentationModel and
%   trainSemanticSegmentationModelExpert. Values above 1 mean the file holds
%   0..255 data, which is then divided by 255.

img = imread(filename);
img = single(img);
if max(img(:)) > 1
    img = img / 255;
end
img = reshape(img, size(img,1), size(img,2), 1);
end

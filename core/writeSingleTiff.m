function writeSingleTiff(filePath, img)
%WRITESINGLETIFF Write one grayscale single-precision TIFF.
%
%   writeSingleTiff(filePath, img) writes the 2-D array img to filePath as
%   an uncompressed, one-sample-per-pixel TIFF whose samples are 32-bit
%   IEEE floating point. filePath must already carry its '.tif' extension
%   and its folder must exist; both were the caller's job before this
%   function existed and still are.
%
%   The tags are written in exactly the order the three hand-written copies
%   used, because the tag order is the order of the IFD entries in the file:
%
%       Photometric         = Tiff.Photometric.MinIsBlack
%       ImageLength         = size(img, 1)
%       ImageWidth          = size(img, 2)
%       BitsPerSample       = 32
%       SampleFormat        = Tiff.SampleFormat.IEEEFP
%       SamplesPerPixel     = 1
%       PlanarConfiguration = Tiff.PlanarConfiguration.Chunky
%
%   No tag value differs between the three callers, so nothing here is a
%   parameter. img is passed to Tiff/write unchanged: no cast, no clamp and
%   no validation, so a caller that hands over the wrong class gets the same
%   Tiff error it got before.
%
%   What the callers pass (all single precision, all 2-D):
%
%     Segmentation/exportAnnotation.m
%         fullfile(path, 'Images', [baseName '.tif']) and
%         single(comet_handles.Imgs_Ori(:,:,1,i)), divided by 255 when its
%         maximum exceeds 1, i.e. a full image in [0,1].
%
%     Segmentation/oldTrainingDataTransform.m
%         fullfile(outputPath, 'Images', [name '.tif']) and im2single of a
%         PNG read from disk (rgb2gray first when it has three channels).
%
%     Segmentation/preprocessPatchDataset.m (local savePatch)
%         fullfile(outImgDir, [name '.tif']) and one patch cut out of such
%         an image, normally patchSize but smaller when the random branch
%         clamps it to the image edge.
%
%   See also Tiff, exportAnnotation, oldTrainingDataTransform,
%   preprocessPatchDataset.

t = Tiff(filePath, 'w');
t.setTag('Photometric',         Tiff.Photometric.MinIsBlack);
t.setTag('ImageLength',         size(img, 1));
t.setTag('ImageWidth',          size(img, 2));
t.setTag('BitsPerSample',       32);
t.setTag('SampleFormat',        Tiff.SampleFormat.IEEEFP);
t.setTag('SamplesPerPixel',     1);
t.setTag('PlanarConfiguration', Tiff.PlanarConfiguration.Chunky);
t.write(img);
t.close();
end

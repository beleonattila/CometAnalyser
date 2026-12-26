function stretched = stretchIntensity(imgs, minValue, maxValue)
%STRETCHINTENSITY Linear stretch of uint8 images from [min, max] to [0, 255].
%
%   stretched = stretchIntensity(imgs, minValue, maxValue) clips imgs to
%   [minValue, maxValue] and maps that range to 0..255. minValue and
%   maxValue have the class of imgs; the caller makes sure they differ.
%
%   The arithmetic stays in uint8 on purpose (integer minus double, times
%   double): that is what rounds and saturates the result, and every mask
%   threshold downstream depends on it.
%
%   See also openImageFolder.

a = double(0);
b = double(255);
c = double(minValue);
d = double(maxValue);

stretched = imgs;
stretched(stretched > maxValue) = maxValue;
stretched(stretched < minValue) = minValue;
stretched = ((stretched - c) .* ((b - a) / (d - c))) + a;
end

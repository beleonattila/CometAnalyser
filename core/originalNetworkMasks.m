function [cometMask, headMask] = originalNetworkMasks(C8, minObjectSize)
%ORIGINALNETWORKMASKS Comet and head masks exactly as the network drew them.
%
%   [cometMask, headMask] = originalNetworkMasks(C8, minObjectSize)
%
%     C8             uint8 [H x W] class map: 1 = head, 2 = tail,
%                    3 = background
%     minObjectSize  objects with fewer pixels are dropped (the "minimum
%                    object size" setting of the app)
%
%     cometMask      uint8 [H x W], 255 on head and tail pixels, else 0
%     headMask       uint8 [H x W], 255 on head pixels, else 0
%
%   There is no threshold, gap closing, hole filling or dilation. The head
%   always lies inside the comet. A comet can have no head, if the network
%   found none.
%
%   See also predictImageSegmentation, postProcessSegmentation.

isComet = C8 == 1 | C8 == 2;
isComet = bwareaopen(isComet, minObjectSize, 4);

cometMask = uint8(isComet) * 255;
headMask  = uint8(isComet & C8 == 1) * 255;
end

function [stack, mismatchName, progress] = readImageStack(stack, folder, names, channel, onNotice, onProgress, progress)
%READIMAGESTACK Read equally sized images into one grey uint8 stack.
%
%   [stack, mismatchName, progress] = readImageStack(stack, folder, names,
%   channel, onNotice, onProgress, progress) fills stack(:,:,1,i) with image
%   names{i} of folder.
%
%     stack       preallocated uint8 [H W 1 N]
%     channel     1, 2 or 3 picks that channel of a multi-channel image,
%                 4 converts it with rgb2gray. Ignored for grey images.
%     onNotice    called as onNotice(kind) at the moment the caller has to
%                 tell the user something:
%                   'converted'   the first image is not uint8
%                   'badChannel'  channel is not 1..4; the assignment that
%                                 follows raises an error
%     onProgress  progress = onProgress(progress, i) after each image. The
%                 value is passed through, e.g. a waitbar handle.
%
%   mismatchName is '' on success, otherwise the first image whose size,
%   channels or frames differ from the image before it; reading stops there.
%   Errors from imread and from the assignment are not caught.
%
%   See also openImageFolder, stretchIntensity.

mismatchName = '';
previousSize = [];
for i = 1:numel(names)
    frame = imread(fullfile(folder, names{i}));
    [row, col, ch, t] = size(frame);
    if i > 1 && ~isequal(previousSize, [row, col, ch, t])
        mismatchName = names{i};
        return
    end
    previousSize = [row, col, ch, t];

    if i == 1 && ~isa(frame, 'uint8')
        onNotice('converted');
    end

    stack(:,:,1,i) = uint8(toGrey(frame, channel, onNotice));
    progress = onProgress(progress, i);
end
end

% -------------------------------------------------------------------------
function frame = toGrey(frame, channel, onNotice)
if size(frame, 3) == 1
    return
end
if channel == 1 || channel == 2 || channel == 3
    frame = frame(:,:,channel);
elseif channel == 4
    frame = rgb2gray(frame);
else
    onNotice('badChannel');
end
end

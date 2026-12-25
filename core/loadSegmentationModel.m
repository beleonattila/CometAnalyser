function [net, info, message] = loadSegmentationModel(modelPath, options)
%LOADSEGMENTATIONMODEL Read a CometAnalyser U-Net segmentation model file.
%
%   [net, info, message] = loadSegmentationModel(modelPath) loads the .mat
%   file at modelPath and returns the network it holds.
%
%   [net, info, message] = loadSegmentationModel(modelPath, ...
%       RequireMetadata=true) additionally rejects a file that has no
%   classNames or no patchSize variable.
%
%   The file contract (CLAUDE.md 4.4, "Segmentation model") is: one of the
%   variables net | netFinal | netAvg holds the network, in that order of
%   preference, plus classNames and patchSize, and optionally imageSize,
%   testIoU and trainingParams. Class order is Head, Tail, Background and
%   the label IDs are 255/127/0. Extra variables are ignored.
%
%   Outputs
%     net       the network object, [] when the file is rejected
%     info      struct, always with the fields netVariable, classNames,
%               patchSize, imageSize, testIoU and trainingParams. A field
%               the file does not hold is []. netVariable is the name of
%               the variable the network came from ('net', 'netFinal' or
%               'netAvg').
%     message   {} when the file is accepted; otherwise a cell column of
%               char rows for the caller to show. The caller owns the
%               dialog: this function never opens one.
%
%   A broken or unreadable file is NOT turned into a message - the error
%   from load() is allowed to propagate, because the two callers word that
%   case differently and both already wrap the call in their own try/catch:
%
%     predictImageSegmentation        {me.message; ''; 'Please select a
%                                      valid model in Segmentation
%                                      Options.'}
%     trainSemanticSegmentationModel  {'Failed to load pre-trained
%                                      model.'; me.message}
%
%   Everything else the two callers do around the load (the model-path
%   pre-validation, the Windows-only `memory` check, the "Loading the
%   model" msgbox, the fprintf on success) also stays in the caller.
%
%   See also predictImageSegmentation, trainSemanticSegmentationModel,
%   semanticsegPatch.

arguments
    modelPath {mustBeTextScalar}
    options.RequireMetadata (1,1) logical = false
end

info = emptyModelInfo();
message = {};

data = load(modelPath);

[net, netVariable] = pickNetwork(data);
if isempty(netVariable)
    net = [];
    message = {'No valid network found in model file.'; ...
               'Expected field: net, netFinal, or netAvg.'};
    return
end

if options.RequireMetadata && ~hasMetadata(data)
    net = [];
    message = {'Model file is missing classNames or patchSize metadata.'; ...
               'Please retrain using the current pipeline.'};
    return
end

info.netVariable = netVariable;
info = copyMetadata(info, data);
end

% -------------------------------------------------------------------------
function [net, netVariable] = pickNetwork(data)
%PICKNETWORK First of net, netFinal, netAvg that the file holds.
candidates = {'net', 'netFinal', 'netAvg'};
for k = 1:numel(candidates)
    if isfield(data, candidates{k})
        net = data.(candidates{k});
        netVariable = candidates{k};
        return
    end
end
net = [];
netVariable = '';
end

% -------------------------------------------------------------------------
function tf = hasMetadata(data)
%HASMETADATA Both classNames and patchSize present.
tf = isfield(data, 'classNames') && isfield(data, 'patchSize');
end

% -------------------------------------------------------------------------
function info = emptyModelInfo()
%EMPTYMODELINFO The info struct with every field present and empty.
info = struct('netVariable', '', 'classNames', [], 'patchSize', [], ...
    'imageSize', [], 'testIoU', [], 'trainingParams', []);
end

% -------------------------------------------------------------------------
function info = copyMetadata(info, data)
%COPYMETADATA Copy the metadata variables the file actually holds.
names = {'classNames', 'patchSize', 'imageSize', 'testIoU', 'trainingParams'};
for k = 1:numel(names)
    if isfield(data, names{k})
        info.(names{k}) = data.(names{k});
    end
end
end

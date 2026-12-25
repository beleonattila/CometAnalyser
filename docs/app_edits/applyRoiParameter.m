function applyRoiParameter(app, parameter, action)
%APPLYROIPARAMETER Change one threshold/dilation value and refresh the comet.
%
%   Shared body of the 16 buttons and sliders that tune the comet shown in
%   the scope. Each App Designer callback becomes one line, e.g.
%       applyRoiParameter(app, 'CometThreshold', 'plus')
%
%   parameter: 'CometThreshold' | 'CometDilation' |
%              'HeadThreshold'  | 'HeadDilation'
%   action:    'less' | 'plus' | 'reset' | 'slider'
%
%   Nothing happens when no comet is in the scope, or for the head
%   parameters when the comet type is not "with tail and head"; a moved
%   slider then jumps back to the stored value.

p = describeParameter(parameter);
type = app.comet_handles.flag_CurrentCometType;
ready = app.comet_handles.ROIshown == 1 && ~isempty(type) && (~p.IsHead || type == 3);
if ~ready
    if strcmp(action, 'slider')
        set(app.(p.Slider), 'Value', p.ToSlider(app.comet_handles.(p.Field)));
    end
    return
end

switch action
    case 'less'
        value = app.comet_handles.(p.Field) - 1;
    case 'plus'
        value = app.comet_handles.(p.Field) + 1;
    case 'reset'
        value = 0;
    case 'slider'
        value = p.FromSlider(get(app.(p.Slider), 'Value'));
    otherwise
        error('applyRoiParameter:unknownAction', 'Unknown action "%s".', action);
end
if value < p.Lowest
    return
end

app.comet_handles.(p.Field) = value;
set(app.(p.Label), 'Text', num2str(value));
if ~strcmp(action, 'slider')
    set(app.(p.Slider), 'Value', p.ToSlider(value));
end
refreshRoiSegmentation(app, p.Part);
end

function p = describeParameter(parameter)
% Thresholds: slider 0..1 <-> -255..255. Dilations: slider 0..1 <-> 0..150.
thresholdToSlider = @(v) 0.5 + v/(255*2);
sliderToThreshold = @(s) round((s-0.5)*(255*2));
dilationToSlider = @(v) v/150;
sliderToDilation = @(s) round(s*150);
switch parameter
    case 'CometThreshold'
        p = pack('CometThAddFactor', 'text_Threshold', 'slider_comet_threshold', ...
            'comet', -Inf, thresholdToSlider, sliderToThreshold);
    case 'CometDilation'
        p = pack('CometSizeDiskDilation', 'text_Dilation', 'slider_comet_Dilation', ...
            'comet', 0, dilationToSlider, sliderToDilation);
    case 'HeadThreshold'
        p = pack('HeadThAddFactor', 'text_ThresholdHead', 'slider_head_threshold', ...
            'head', -Inf, thresholdToSlider, sliderToThreshold);
    case 'HeadDilation'
        p = pack('HeadSizeDiskDilation', 'text_DilationHead', 'slider_head_Dilation', ...
            'head', 0, dilationToSlider, sliderToDilation);
    otherwise
        error('applyRoiParameter:unknownParameter', 'Unknown parameter "%s".', parameter);
end
end

function p = pack(field, label, slider, part, lowest, toSlider, fromSlider)
p = struct('Field', field, 'Label', label, 'Slider', slider, 'Part', part, ...
    'IsHead', strcmp(part, 'head'), 'Lowest', lowest, ...
    'ToSlider', toSlider, 'FromSlider', fromSlider);
end

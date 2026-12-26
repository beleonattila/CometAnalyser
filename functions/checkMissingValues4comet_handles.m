function [bool, comet_handles] = checkMissingValues4comet_handles(comet_handles)
% AUTHOR: Attila Beleon (E-mail: beleonattila@gmail.com)
% DATE: Jan 11, 2022
% Updated: February 17, 2022
% NAME: checkMissingValues4comet_handles (version 1.0)
%
% Check missing values in handle and ask for input.
%
% INPUT:
%   comet_handles                 Handles of the application (app.comet_handles).
%

% Copyright © 2022 Filippo Piccinini and Attila Beleon.
% Contacts: filippo.piccinini85@gmail.com and beleonattila@gmail.com
% All rights reserved.
% 
% CometAnalyser and all related material is licensed
% under the: 3-clause BSD License.
%
% This software and all related material is provided by the copyright
% holders and contributors "as is" and any express or implied warranties,
% including, but not limited to, the implied warranties of merchantability
% and fitness for a particular purpose are disclaimed. In no event shall
% <copyright holder> be liable for any direct, indirect, incidental,
% special, exemplary, or consequential damages (including, but not limited
% to, procurement of substitute goods or services; loss of use, data, or
% profits; or business interruption) however caused and on any theory of
% liability, whether in contract, strict liability, or tort (including
% negligence or otherwise) arising in any way out of the use of this
% software, even if advised of the possibility of such damage.

bool = 0;
% Image path
while bool == 0
    if isempty(comet_handles.PathInputFolderOriginal)
        uiwait(helpdlg('Input image folder path is missing. Please set the path...'))
        newPath = uigetdir;
        if ~isempty(newPath)
            if isnumeric(newPath)
                return
            else
                bool = 1;
                comet_handles.PathInputFolderOriginal = newPath;
            end
        end
    else
        bool = 1;
    end
end

% Fluorescent or Silver stained
if isempty(comet_handles.FluorescenceImages)
    comet_handles.FluorescenceImages = askStaining();
    if isempty(comet_handles.FluorescenceImages)
        bool = 0;
        return
    end
end

% Image extension
if isempty(comet_handles.ImageFormat)
    comet_handles.ImageFormat = askImageFormat();
    if isempty(comet_handles.ImageFormat)
        bool = 0;
        return
    end
end

% Image size and number of images
[w,h,~,n] = size(comet_handles.Imgs_Composed);
comet_handles.ImageSize = [w, h];
comet_handles.NumImages = n;

% Set DirList

if isempty(comet_handles.dirList)
    dirBool = 1;
    while dirBool
        tempDirList = dir([comet_handles.PathInputFolderOriginal,filesep,'*.',comet_handles.ImageFormat]);
        if ~isempty(tempDirList)
            dirBool = 0;
            comet_handles.dirList = tempDirList;
        else
            uiwait(helpdlg('Input image folder path is missing. Please set the path...'))
            bool = 0;
            while bool == 0
                if isempty(comet_handles.PathInputFolderOriginal)
                    uiwait(helpdlg('Input image folder path is missing. Please set the path...'))
                    newPath = uigetdir;
                    if ~isempty(newPath)
                        if isnumeric(newPath)
                            return
                        else
                            bool = 1;
                            comet_handles.PathInputFolderOriginal = newPath;
                        end
                    end
                end
            end
            newFormat = askImageFormat();
            if isempty(newFormat)
                return
            end
            comet_handles.ImageFormat = newFormat;
        end
    end
end

% Set image names
if isempty(comet_handles.ImgsNames)
    comet_handles.ImgsNames = comet_handles.dirList.name;
end

% Set index of shown image
if isempty(comet_handles.IndImgShown)
    comet_handles.IndImgShown = 1;
end

comet_handles = convertLayers(comet_handles);

comet_handles.Imgs_Ori = comet_handles.Imgs_Stretched(:,:,1,:);
comet_handles.Imgs_Composed = [];

bool = 1;
end

% -------------------------------------------------------------------------
function isFluorescent = askStaining()
% 0 silver stained, 1 fluorescent, [] when the user closed the dialog.
isFluorescent = [];
answer = questdlg('Is this project SILVER STAINED or FLUORESCENT?','Project type','Silver Stained','Fluorescent','Silver Stained');
if ~isempty(answer)
    isFluorescent = double(~strcmp(answer,'Silver Stained'));
end
end

% -------------------------------------------------------------------------
function imageFormat = askImageFormat()
% [] when the user cancelled.
imageFormat = [];
uiwait(helpdlg('Please set the format of images.'))
extensionTypes = {'jpg','bmp','png','tif','tiff'};
answer = listdlg('PromptString','Image format','SelectionMode','single','ListString',extensionTypes);
if ~isempty(answer)
    imageFormat = extensionTypes{answer};
end
end

% -------------------------------------------------------------------------
function comet_handles = convertLayers(comet_handles)
% Build the ID layers of Imgs_Stretched from the old Imgs_Composed.
if ~isempty(comet_handles.Classes)
    comet_handles.ClassCounter = numel(fieldnames(comet_handles.Classes));
    comet_handles = classVersionControl(comet_handles);
    return
end

converted = oldComposed2NewStretched(comet_handles.Imgs_Composed);
if isempty(comet_handles.Imgs_Stretched)
    comet_handles.Imgs_Stretched = converted;
else
    comet_handles.Imgs_Stretched(:,:,2:3,:) = converted(:,:,2:3,:);
end
end
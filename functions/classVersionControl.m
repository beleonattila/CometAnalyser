function comet_handles = classVersionControl(comet_handles)
% AUTHOR: Attila Beleon (E-mail: beleonattila@gmail.com)
% DATE: February 4, 2021
% Updated: February 18, 2022
% NAME: classVersionControl (version 1.0)
%
% Converting old class structure to the latest version.
%
% INPUT:
%   comet_handles       Original comet_handles
%
% OUTPUT:
%   comet_handles       Corrected comet_handles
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

numClasses = numel(fieldnames(comet_handles.Classes));
wb = waitbar(0,sprintf('Converting class structure. Please wait...\n %d / %d class(es)',0,numClasses));
comet_handles = convertLegacyClasses(comet_handles, @(fraction, i) showProgress(wb, fraction, i, numClasses));
if ishandle(wb), close(wb), end
end

function showProgress(wb, fraction, i, numClasses)
if ishandle(wb)
    waitbar(fraction,wb,sprintf('Converting class structure. Please wait...\n %d / %d class(es)',i,numClasses));
end
end
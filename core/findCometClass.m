function [classIdx, memberIdx] = findCometClass(Classes, imName, cometID)
%FINDCOMETCLASS Which class owns the comet (imName, cometID)?
%
%   [classIdx, memberIdx] = findCometClass(Classes, imName, cometID)
%   searches comet_handles.Classes for the member that carries both the
%   image name and the comet ID.
%
%     classIdx    index into fieldnames(Classes), empty when not found
%     memberIdx   index/indices into that class's Members, empty when not
%                 found. More than one index means the class list holds a
%                 duplicate; the caller decides what to do about it
%                 (clickOnCometSelection deletes the extras).
%
%   The classes are searched in fieldnames() order and the search stops at
%   the first class that has a match, which is what the hand-written copies
%   in clickOnCometSelection and removeComet did. A class whose Members is
%   empty is skipped.
%
%   NOT used by ROI_processing, on purpose. Its copy of this loop has no
%   empty-Members guard and leaves `idToShow` undefined when nothing
%   matches, so it raises an error where this function would report "not
%   found" (plan item B11). Switching it over would change behaviour, which
%   the refactoring stages are not allowed to do; it waits for a decision
%   on B11.
%
%   See also clickOnCometSelection, removeComet, addComet.

classIdx = [];
memberIdx = [];

classNames = fieldnames(Classes);
for i = 1:numel(classNames)
    members = Classes.(classNames{i}).Members;
    if isempty(members)
        continue
    end
    imFilter = strcmp({members.ImName}, imName);
    cometIDFilter = [members.cometID] == cometID;
    if any(imFilter & cometIDFilter)
        memberIdx = find(imFilter & cometIDFilter);
        classIdx = i;
        return
    end
end
end

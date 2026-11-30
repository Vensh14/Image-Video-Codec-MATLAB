function [frameTypes, refFrameIdx, iFrameIdx, pFrameIdx, bFrameIdx, bFramePastRef, bFrameFutureRef] = classify_gop_frames(numFrames, GOP, refSpacing)

    % Assign frame types (I, P, B) based on GOP structure
    frameTypes = cell(numFrames,1);

    for i = 1:numFrames
        % Position of current frame inside the GOP
        posInGOP = mod(i-1, GOP);

        % First frame of GOP is an I frame
        if posInGOP == 0
            frameTypes{i} = 'I';        % First frame of GOP is an I frame
 
        elseif mod(posInGOP, refSpacing) == 0
            frameTypes{i} = 'P';        % Reference interval frames are P frames
            
        else
            frameTypes{i} = 'B';        % Remaining frames are B frames
        end
    end

    % Collect I and P frame positions as reference frames
    refFrameIdx = [];

    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'I') || strcmp(frameTypes{i}, 'P')
            refFrameIdx(end+1) = i; %#ok<AGROW>
        end
    end

    % Convert B frames without future reference into P frames
    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'B')
            futureCandidates = refFrameIdx(refFrameIdx > i);
            if isempty(futureCandidates)
                frameTypes{i} = 'P';
            end
        end
    end

    % Separate frame indices according to their type
    refFrameIdx = []; 
    bFrameIdx = []; 
    iFrameIdx = []; 
    pFrameIdx = [];


    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'I')
            iFrameIdx(end+1) = i; refFrameIdx(end+1) = i; %#ok<AGROW>
        elseif strcmp(frameTypes{i}, 'P')
            pFrameIdx(end+1) = i; refFrameIdx(end+1) = i; %#ok<AGROW>
        else
            bFrameIdx(end+1) = i; %#ok<AGROW>
        end
    end

    % Find reference frames used by each B frame
    numB = length(bFrameIdx);
    bFramePastRef = zeros(numB, 1);
    bFrameFutureRef = zeros(numB, 1);
    for k = 1:numB
        bIdx = bFrameIdx(k);

        % Find nearest previous reference frame
        pastCandidates = refFrameIdx(refFrameIdx < bIdx);
        bFramePastRef(k) = pastCandidates(end);

        % Find nearest next reference frame
        futureCandidates = refFrameIdx(refFrameIdx > bIdx);
        bFrameFutureRef(k) = futureCandidates(1);
    end
end

%{
%#ok<AGROW> is a MATLAB code analyzer warning suppression comment.
%}
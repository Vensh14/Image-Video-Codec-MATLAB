function targetThisFrame = next_frame_bit_target(remainingBits, remainingCount, idx)
% NEXT_FRAME_BIT_TARGET  Splits the remaining bit budget evenly across the
% remaining frames of a given type.
%
% REFACTOR NOTE: the expression `remainingBitsX / (numX - idx + 1)` was
% repeated three times (once per frame-type stage) inside
% video_bitrate_compression.m with only the variable names changed. It is
% now this one function.
%
%   remainingBits   : bits left in this frame type's budget
%   remainingCount  : total number of frames of this type
%   idx             : 1-based index of the CURRENT frame within its stage loop
%
%   targetThisFrame : bit budget for the current frame

    targetThisFrame = remainingBits / (remainingCount - idx + 1);
    % Divide what's left evenly across this frame and all frames still to come
end

function print_bitrate_frame_progress(frameIdx, numFrames, frameTypeLabel, compressedSize, targetThisFrame, psnrVal, oldScale, newScale)
% PRINT_BITRATE_FRAME_PROGRESS  Prints one progress line for bitrate-target encoding.
%
% REFACTOR NOTE: this exact fprintf call (only the frame-type letter
% differed) was copy-pasted three times inside video_bitrate_compression.m.

    fprintf('Frame %3d/%3d [%s] | Bits: %7d | Target: %7.0f | PSNR: %5.2f dB | Scale: %.3f -> %.3f\n', ...
        frameIdx, numFrames, frameTypeLabel, compressedSize, targetThisFrame, psnrVal, oldScale, newScale);
end

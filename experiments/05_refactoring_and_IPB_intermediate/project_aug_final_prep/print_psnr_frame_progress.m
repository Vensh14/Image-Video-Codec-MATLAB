function print_psnr_frame_progress(frameIdx, numFrames, frameTypeLabel, compressedSize, psnrVal, targetPSNR, oldScale, newScale)
% PRINT_PSNR_FRAME_PROGRESS  Prints one progress line for PSNR-target encoding.
%
% REFACTOR NOTE: this exact fprintf call (only the frame-type letter
% differed) was copy-pasted three times inside video_psnr_compression.m.

    fprintf('Frame %3d/%3d [%s] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
        frameIdx, numFrames, frameTypeLabel, compressedSize, psnrVal, targetPSNR, oldScale, newScale);
end

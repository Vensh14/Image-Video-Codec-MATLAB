function [reconstructedRGB, psnrVal] = finalize_reconstruction(Y_reconstructed, Cb_reconstructed, Cr_reconstructed, originalRows, originalCols, referenceRGB, clipChromaBeforeUpsample)
% FINALIZE_RECONSTRUCTION  Turns reconstructed Y/Cb/Cr planes back into a
% croppable RGB frame and measures PSNR against the original.
%
% REFACTOR NOTE: the "clip to [0,255] -> upsample chroma back to full
% resolution -> stack into YCbCr -> ycbcr2rgb -> crop off padding ->
% compute PSNR" sequence was duplicated at the end of compress_p_frame.m,
% compress_b_frame.m and intra_compression.m. It is now this one
% function.
%
%   Y_reconstructed, Cb_reconstructed, Cr_reconstructed : reconstructed planes
%       (Cb/Cr are still at half resolution and may be padded)
%   originalRows, originalCols : pre-padding frame size to crop back to
%   referenceRGB : the original RGB frame, used only for the PSNR comparison
%   clipChromaBeforeUpsample : (optional, default true) if true, clips Cb/Cr
%       to [0,255] BEFORE upsampling (matches compress_p_frame/compress_b_frame
%       behavior); if false, upsamples first and clips after (matches the
%       original intra_compression behavior). Kept as a flag rather
%       than silently picking one, since the two orders can give very
%       slightly different results at the [0,255] boundary.
%
%   reconstructedRGB : final cropped uint8 RGB frame
%   psnrVal          : PSNR of reconstructedRGB vs referenceRGB

    if nargin < 7
        clipChromaBeforeUpsample = true;
        % Default matches the more common P/B-frame behavior
    end

    Y_reconstructed = min(max(Y_reconstructed, 0), 255);
    % Clip luma to valid pixel range

    if clipChromaBeforeUpsample
        Cb_reconstructed = min(max(Cb_reconstructed, 0), 255);
        Cr_reconstructed = min(max(Cr_reconstructed, 0), 255);
        % Clip chroma BEFORE upsampling
    end

    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    % Upsample chroma channels back to full (Y) resolution before recombining

    if ~clipChromaBeforeUpsample
        Cb_reconstructed = min(max(Cb_reconstructed, 0), 255);
        Cr_reconstructed = min(max(Cr_reconstructed, 0), 255);
        % Clip chroma AFTER upsampling (original intra_compression order)
    end

    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;
    % Stack the three planes back into one YCbCr image

    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    % Convert back to RGB color space

    reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);
    % Crop off the block-alignment padding to restore the original frame size

    psnrVal = psnr(uint8(reconstructedRGB), uint8(referenceRGB));
    % Measure reconstruction quality against the original frame
end

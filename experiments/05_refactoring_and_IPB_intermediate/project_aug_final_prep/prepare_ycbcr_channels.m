function [Y, Cb, Cr, originalRows, originalCols] = prepare_ycbcr_channels(rgbFrame, blockSizeY, blockSizeC)
% PREPARE_YCBCR_CHANNELS  Converts an RGB frame to padded, chroma-subsampled
% YCbCr channels ready for block-based encoding.
%
% REFACTOR NOTE: this "rgb2ycbcr -> split channels -> 4:2:0 subsample chroma
% -> pad each channel to a block-size multiple" sequence was duplicated
% (with minor variations) in image_compression.m, intra_compression.m,
% compress_p_frame.m (x2, for curr+prev) and compress_b_frame.m (x3, for
% curr+past+future). It is now this one function, called once per frame.
%
%   rgbFrame   : HxWx3 RGB image/frame
%   blockSizeY : block size the Y channel must be padded to a multiple of
%                (8 for single-frame intra/sub codecs, or the macroblock
%                size e.g. 16 for P/B frame motion compensation)
%   blockSizeC : block size the Cb/Cr channels must be padded to a multiple
%                of (8 for single-frame codecs, or macroblock/2 for P/B frames)
%
%   Y, Cb, Cr             : padded, (chroma) subsampled channels
%   originalRows/originalCols : size of the frame BEFORE padding (needed later
%                                to crop the reconstructed frame back to size)

    ycbcr_Img = rgb2ycbcr(rgbFrame);
    % Convert RGB to YCbCr color space (luma + two chroma channels)

    [originalRows, originalCols, ~] = size(ycbcr_Img);
    % Remember the pre-padding size so callers can crop back to it later

    Y  = ycbcr_Img(:,:,1);
    Cb = ycbcr_Img(:,:,2);
    Cr = ycbcr_Img(:,:,3);
    % Split into the three channels

    Cb = imresize(Cb, 0.5, 'bilinear');
    Cr = imresize(Cr, 0.5, 'bilinear');
    % 4:2:0 chroma subsampling: halve Cb/Cr resolution (Y stays full size),
    % since the eye is much less sensitive to color detail than to luma

    Y  = pad_to_multiple(Y,  blockSizeY);
    Cb = pad_to_multiple(Cb, blockSizeC);
    Cr = pad_to_multiple(Cr, blockSizeC);
    % Pad every channel so its dimensions are an exact multiple of its
    % respective block size (needed so the block loops below never run
    % off the edge of the frame)
end

function [all_rle, rle_lengths] = encode_channel_blocks(channel, Q, T)
% ENCODE_CHANNEL_BLOCKS  Tiles a channel into non-overlapping 8x8 blocks and
% encodes each one with encode_process.
%
% REFACTOR NOTE: image_compression.m had this exact loop copy-pasted
% three times (once for Y, once for Cb, once for Cr - differing only by
% variable names and which quantization matrix was passed in). It is now
% this one function, called once per channel.
%
%   channel : 2D channel whose dimensions are already a multiple of 8
%   Q       : 8x8 quantization matrix for this channel (Q_Y or Q_C)
%   T       : 8x8 DCT transform matrix
%
%   all_rle     : every block's RLE rows, stacked into one Nx2 matrix
%   rle_lengths : per-block row count into all_rle (needed to split it back
%                 apart again during decoding)

    numBlocks = (size(channel,1)/8) * (size(channel,2)/8);
    % Total number of 8x8 blocks in this channel

    all_rle = cell(numBlocks,1);
    rle_lengths = zeros(numBlocks,1);
    blockIndex = 1;

    for row = 1:8:size(channel,1)
        for col = 1:8:size(channel,2)
            block = channel(row:row+7, col:col+7);
            % Grab this 8x8 tile

            rle = encode_process(block, Q, T);
            % Encode it (level shift + DCT + quantize + zigzag + RLE)

            all_rle{blockIndex} = rle;
            rle_lengths(blockIndex) = size(rle,1);
            blockIndex = blockIndex + 1;
        end
    end

    all_rle = vertcat(all_rle{:});
    % Flatten the per-block cell array into one big [value,count] matrix
end

function reconstructed = decode_channel_blocks(rle, rle_lengths, Q, T, channelSize)
% DECODE_CHANNEL_BLOCKS  Reverses encode_channel_blocks.m: splits a stacked
% RLE matrix back into per-block chunks (using rle_lengths) and decodes
% each 8x8 block with decode_process, tiling them back into a full channel.
%
% REFACTOR NOTE: image_compression.m had this exact loop copy-pasted
% three times (once for Y, once for Cb, once for Cr). It is now this one
% function, called once per channel.
%
%   rle         : stacked [value,count] RLE matrix for the whole channel
%   rle_lengths : per-block row count into rle (from encode_channel_blocks.m)
%   Q           : 8x8 quantization matrix for this channel (Q_Y or Q_C)
%   T           : 8x8 DCT transform matrix
%   channelSize : [rows, cols] the reconstructed channel should have
%
%   reconstructed : the tiled-back-together channel

    reconstructed = zeros(channelSize);
    idx = 1;
    blockIndex = 1;

    for row = 1:8:channelSize(1)
        for col = 1:8:channelSize(2)
            n = rle_lengths(blockIndex);
            % How many RLE rows belong to this particular block

            decoded = decode_process(rle(idx:idx+n-1, :), Q, T);
            % Decode just this block's slice of the stacked RLE matrix

            reconstructed(row:row+7, col:col+7) = decoded;

            idx = idx + n;
            blockIndex = blockIndex + 1;
        end
    end
end

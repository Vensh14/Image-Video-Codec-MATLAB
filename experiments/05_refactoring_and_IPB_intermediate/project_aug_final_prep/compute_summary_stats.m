function [totalBits, achievedBitrate, avgPSNR, compressionRatio] = compute_summary_stats(bitsUsedPerFrame, psnrList, numFrames, frameRate, frames)
% COMPUTE_SUMMARY_STATS  Computes the end-of-run performance numbers
% (achieved bitrate, average PSNR, compression ratio).
%
% REFACTOR NOTE: this exact block of arithmetic was duplicated between
% video_bitrate_compression.m and video_psnr_compression.m. It is now this
% one function.
%
%   bitsUsedPerFrame : per-frame compressed size in bits
%   psnrList         : per-frame PSNR in dB
%   numFrames        : total number of frames encoded
%   frameRate        : video frame rate (frames per second)
%   frames           : cell array of original frames (used to get the
%                       uncompressed size of one frame for the ratio)
%
%   totalBits        : sum of bits used across all frames
%   achievedBitrate  : bits per second actually achieved
%   avgPSNR          : mean PSNR across all frames
%   compressionRatio : uncompressed size / compressed size

    totalBits = sum(bitsUsedPerFrame);

    achievedBitrate = (totalBits / numFrames) * frameRate;
    % Average bits-per-frame times frames-per-second = bits per second

    avgPSNR = mean(psnrList);

    totalOriginalBits = numel(frames{1}) * 8 * numFrames;
    % Uncompressed size: pixels-per-frame * 8 bits/byte-channel-sample * frame count
    % (assumes every frame is the same size as the first frame)

    compressionRatio = totalOriginalBits / totalBits;
end

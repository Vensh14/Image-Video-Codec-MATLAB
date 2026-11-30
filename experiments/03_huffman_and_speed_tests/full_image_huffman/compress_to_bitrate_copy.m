function [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)
% COMPRESS_TO_BITRATE  Adaptively finds the compression scale that best
% satisfies a given bit budget, maximizing PSNR without exceeding targetBits.
%
%   [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)

    lowScale  = 0.1;
    highScale = 1;
    [sizeBits, ~, ~] = image_compression_sub(rgb_Img, highScale, T);

    maxDoublings = 15;
    doubling = 0;
    while sizeBits > targetBits && doubling < maxDoublings
        lowScale  = highScale;
        highScale = highScale * 2;
        [sizeBits, ~, ~] = image_compression_sub(rgb_Img, highScale, T);
        doubling = doubling + 1;
    end

    if doubling >= maxDoublings && sizeBits > targetBits
        warning('Target bitrate %d may be unreachable for this image even at high compression.', targetBits);
    end

    bestScale = highScale;
    tol = 0.01;
    while (highScale - lowScale) > tol
        midScale = (lowScale + highScale) / 2;
        [sizeBits, ~, ~] = image_compression_sub(rgb_Img, midScale, T);
        if sizeBits <= targetBits
            bestScale = midScale;
            highScale = midScale;
        else
            lowScale = midScale;
        end
    end

    [finalSize, finalPSNR, finalRGB] = image_compression_sub(rgb_Img, bestScale, T);
end
function [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)
% COMPRESS_TO_BITRATE  Adaptively finds the compression scale that best
% satisfies a given bit budget, maximizing PSNR without exceeding targetBits.
%
%   [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)

    lowScale  = 0.1;
    highScale = 1;
    [sizeBits, bestData] = image_compression_encode_only(rgb_Img, highScale, T);
    % Encode-only check, also keep the encoded data in case this scale ends up being the answer

    maxDoublings = 15;
    doubling = 0;
    prevSize = -1;

    while sizeBits > targetBits && doubling < maxDoublings
        if sizeBits == prevSize
            warning('Compressed size has stopped shrinking (%d bits) - target %d bits may be unreachable for this image.', sizeBits, targetBits);
            break;
        end
        prevSize = sizeBits;

        lowScale  = highScale;
        highScale = highScale * 2;
        [sizeBits, bestData] = image_compression_encode_only(rgb_Img, highScale, T);
        % Encode-only check during doubling, keep this data too - it may become the final answer
        doubling = doubling + 1;
    end

    if doubling >= maxDoublings && sizeBits > targetBits
        warning('Target bitrate %d may be unreachable for this image even at high compression.', targetBits);
    end

    bestScale = highScale;
    finalSize = sizeBits;
    % bestData already holds the encode-only result for this scale from the loop above

    tol = 0.01;
    while (highScale - lowScale) > tol
        midScale = (lowScale + highScale) / 2;
        [sizeBits, midData] = image_compression_encode_only(rgb_Img, midScale, T);
        % Encode-only check at the midpoint, keep its data in case it becomes the new best
        if sizeBits <= targetBits
            bestScale = midScale;
            finalSize = sizeBits;
            bestData = midData;
            % This midpoint fits - it's the new best answer, keep its encoded data
            highScale = midScale;
        else
            lowScale = midScale;
        end
    end

    [finalRGB, finalPSNR] = image_compression_decode_only(bestData, rgb_Img, T);
    % Decode using the ALREADY-ENCODED data from the winning scale - no re-encoding needed
end


%{
function [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)
% COMPRESS_TO_BITRATE Uses Modified Regula Falsi (Illinois Algorithm)
% for fast bracketed convergence while guaranteeing size <= targetBits.

    % 1. Initial Bracket Setup
    lowScale  = 0.1;
    highScale = 1.0;
    
    [sizeLow,  dataLow]  = image_compression_encode_only(rgb_Img, lowScale, T);
    [sizeHigh, dataHigh] = image_compression_encode_only(rgb_Img, highScale, T);

    % Expand highScale if 1.0 is still too large
    maxDoublings = 10; doubling = 0;
    while sizeHigh > targetBits && doubling < maxDoublings
        lowScale  = highScale;
        sizeLow   = sizeHigh;
        highScale = highScale * 2;
        [sizeHigh, dataHigh] = image_compression_encode_only(rgb_Img, highScale, T);
        doubling = doubling + 1;
    end

    % Record default valid high-scale candidate (guaranteed <= targetBits)
    bestScale = highScale;
    finalSize = sizeHigh;
    bestData  = dataHigh;

    % 2. Modified Regula Falsi (Illinois Variant)
    tol = 0.01;
    maxIter = 10;
    iter = 0;

    % Working errors (f(x) = sizeBits - targetBits)
    fLow  = double(sizeLow)  - double(targetBits);
    fHigh = double(sizeHigh) - double(targetBits);

    while (highScale - lowScale) > tol && iter < maxIter
        iter = iter + 1;

        % Linear interpolation formula (Regula Falsi step)
        midScale = lowScale - fLow * ((highScale - lowScale) / (fHigh - fLow));
        
        % Safety fallback: keep step inside bracket boundaries
        midScale = max(lowScale + 0.01, min(highScale - 0.01, midScale));

        [sizeMid, midData] = image_compression_encode_only(rgb_Img, midScale, T);
        fMid = double(sizeMid) - double(targetBits);

        if sizeMid <= targetBits
            % Valid candidate: fits in budget!
            bestScale = midScale;
            finalSize = sizeMid;
            bestData  = midData;
            
            % Update upper bound
            highScale = midScale;
            fHigh = fMid;
            
            % Illinois modification: modify fLow if bound stalled
            fLow = fLow / 2;
            
            % Early exit: within 0.5% below target
            if (targetBits - sizeMid) / targetBits <= 0.005
                break;
            end
        else
            % Exceeds budget: update lower bound
            lowScale = midScale;
            fLow = fMid;
            
            % Illinois modification: modify fHigh if bound stalled
            fHigh = fHigh / 2;
        end
    end

    % 3. Decode winning candidate
    [finalRGB, finalPSNR] = image_compression_decode_only(bestData, rgb_Img, T);
end

%}


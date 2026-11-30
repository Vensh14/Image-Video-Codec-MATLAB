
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
% COMPRESS_TO_BITRATE  Finds the optimal DCT quantization scale for a target 
% bit budget using Log-Linear Regula Falsi search.
%
% Guaranteed: finalSize <= targetBits while maximizing PSNR.

    % 1. Initial Bracket Setup
    lowScale  = 0.1;
    highScale = 1.0;
    
    [sizeLow,  dataLow]  = image_compression_encode_only(rgb_Img, lowScale, T);
    [sizeHigh, dataHigh] = image_compression_encode_only(rgb_Img, highScale, T);
    
    % Expand highScale exponentially if 1.0 is still too large (over budget)
    maxDoublings = 10; 
    doubling = 0;
    while sizeHigh > targetBits && doubling < maxDoublings
        lowScale  = highScale;
        sizeLow   = sizeHigh;
        highScale = highScale * 2;
        [sizeHigh, dataHigh] = image_compression_encode_only(rgb_Img, highScale, T);
        doubling = doubling + 1;
    end
    
    % Track the best candidate that respects the bit budget
    bestScale = highScale;
    finalSize = sizeHigh;
    bestData  = dataHigh;

    % If lowScale already satisfies target (e.g. image naturally highly compressible)
    if sizeLow <= targetBits
        bestScale = lowScale;
        finalSize = sizeLow;
        bestData  = dataLow;
        [finalRGB, finalPSNR] = image_compression_decode_only(bestData, rgb_Img, T);
        return;
    end

    % 2. Log-Linear Regula Falsi Search Loop
    tol = 0.01;
    maxIter = 8; 
    iter = 0;
    
    % Target in log domain
    logTarget = log(double(targetBits));
    
    % Working log values
    logS_low  = log(lowScale);
    logS_high = log(highScale);
    logB_low  = log(double(sizeLow));
    logB_high = log(double(sizeHigh));

    while (highScale - lowScale) > tol && iter < maxIter
        iter = iter + 1;
        
        % Log-linear interpolation step
        slope = (logB_high - logB_low) / (logS_high - logS_low);
        if abs(slope) < 1e-6
            midScale = (lowScale + highScale) / 2; % Fallback if slope is flat
        else
            logEstS  = logS_low + (logTarget - logB_low) / slope;
            midScale = exp(logEstS);
        end
        
        % Guard boundaries to prevent stepping out of bracket
        midScale = max(lowScale + 0.005, min(highScale - 0.005, midScale));
        
        [sizeMid, midData] = image_compression_encode_only(rgb_Img, midScale, T);
        
        if sizeMid <= targetBits
            % Fits in budget -> Record candidate and contract upper scale
            bestScale = midScale;
            finalSize = sizeMid;
            bestData  = midData;
            
            highScale = midScale;
            logS_high = log(highScale);
            logB_high = log(double(sizeMid));
            
            % Stalling protection (Illinois dampening)
            logB_low = logB_low + 0.5 * (logTarget - logB_low);
            
            % Early exit if within 0.5% below target
            if (targetBits - sizeMid) / targetBits <= 0.005
                break;
            end
        else
            % Exceeds budget -> Contract lower scale
            lowScale = midScale;
            logS_low = log(lowScale);
            logB_low = log(double(sizeMid));
            
            % Stalling protection (Illinois dampening)
            logB_high = logB_high - 0.5 * (logB_high - logTarget);
        end
    end
    
    % 3. Decode winning candidate once (no re-encoding needed)
    [finalRGB, finalPSNR] = image_compression_decode_only(bestData, rgb_Img, T);
end
%}
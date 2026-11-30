% Function definition: adaptively searches for the optimal quantization scale factor to meet a target bit budget
function [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)
% COMPRESS_TO_BITRATE  Adaptively finds the compression scale that best
% satisfies a given bit budget, maximizing PSNR without exceeding targetBits.
%
%   [bestScale, finalSize, finalPSNR, finalRGB] = compress_to_bitrate(rgb_Img, targetBits, T)

    % Set initial lower boundary for scale search (fine quantization / higher bit size)
    lowScale  = 0.1;
    % Set initial upper boundary for scale search (coarser quantization / lower bit size)
    highScale = 1;
    
    % Perform initial encode-only test run at highScale (1) to measure resulting bit size
    [sizeBits, bestData] = image_compression_encode_only(rgb_Img, highScale, T);
    % Encode-only check, also keep the encoded data in case this scale ends up being the answer
    
    % Define maximum allowable range doublings to prevent an infinite loop if budget is unreachable
    maxDoublings = 15;
    % Initialize counter for range doubling iterations
    doubling = 0;
    % Initialize variable to track bit size from previous iteration to detect stagnation
    prevSize = -1;
    
    % Exponentially increase highScale until bit size drops below target budget or max doublings reached
    while sizeBits > targetBits && doubling < maxDoublings
        % Check if bit size stopped decreasing despite scaling up
        if sizeBits == prevSize
            % Display warning in command window if bit size cannot shrink further
            warning('Compressed size has stopped shrinking (%d bits) - target %d bits may be unreachable for this image.', sizeBits, targetBits);
            % Break out of exponential search loop early
            break;
        % End stagnation check
        end
        
        % Update previous size variable with current bit size
        prevSize = sizeBits;
        % Shift lower search scale up to current high scale
        lowScale  = highScale;
        % Double high scale factor to increase quantization coarseness
        highScale = highScale * 2;
        
        % Test new highScale using fast encode-only pass
        [sizeBits, bestData] = image_compression_encode_only(rgb_Img, highScale, T);
        % Encode-only check during doubling, keep this data too - it may become the final answer
        
        % Increment range doubling counter
        doubling = doubling + 1;
    % End exponential scale search loop
    end
    
    % Check if maximum doubling limit was hit while still exceeding bit budget
    if doubling >= maxDoublings && sizeBits > targetBits
        % Display warning message indicating target bit rate is too low
        warning('Target bitrate %d may be unreachable for this image even at high compression.', targetBits);
        % End check
    end
    
    % Initialize best scale variable with current high scale
    bestScale = highScale;
    % Initialize final compressed size with current size bits
    finalSize = sizeBits;
    % bestData already holds the encode-only result for this scale from the loop above
    
    % Set convergence tolerance for bisection search scale range
    tol = 0.01;
    
    % Perform binary search (bisection) to refine scale factor precision within [lowScale, highScale]
    while (highScale - lowScale) > tol
        % Calculate midpoint scale factor between low and high bounds
        midScale = (lowScale + highScale) / 2;
        
        % Evaluate bit count at midScale using fast encode-only pass
        [sizeBits, midData] = image_compression_encode_only(rgb_Img, midScale, T);
        % Encode-only check at the midpoint, keep its data in case it becomes the new best
        
        % Check if midpoint bit count meets or stays under target budget
        if sizeBits <= targetBits
            % Update best scale output with midpoint scale
            bestScale = midScale;
            % Update final size output with midpoint bit count
            finalSize = sizeBits;
            % Save midData payload as candidate winning encoded structure
            bestData = midData;
            % This midpoint fits - it's the new best answer, keep its encoded data
            
            % Narrow upper search boundary to midpoint scale
            highScale = midScale;
        else
            % If midpoint exceeds budget, raise lower boundary to midScale
            lowScale = midScale;
        % End budget check
        end
    % End binary bisection search loop
    end
    
    % Decode reconstructed image and calculate final PSNR using saved winning encoded data structure
    [finalRGB, finalPSNR] = image_compression_decode_only(bestData, rgb_Img, T);
    % Decode using the ALREADY-ENCODED data from the winning scale - no re-encoding needed

% End function definition
end
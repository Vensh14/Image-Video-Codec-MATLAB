% --- Midpoint Scale Pre-Calibration for Bitrate ---
function calibratedScale = calibrate_scale_midpoint(encodeFcn, targetBits)
    lowScale  = 0.1;
    highScale = 1.0;
    
    [sizeBits, ~, ~] = encodeFcn(highScale);
    
    % Step 1: Exponential doubling to find upper bound
    maxDoublings = 10;
    doubling = 0;
    prevSize = -1;
    
    while sizeBits > targetBits && doubling < maxDoublings
        if sizeBits == prevSize, break; end
        prevSize  = sizeBits;
        lowScale  = highScale;
        highScale = highScale * 2;
        [sizeBits, ~, ~] = encodeFcn(highScale);
        doubling  = doubling + 1;
    end
    
    calibratedScale = highScale;
    
    % Step 2: Binary Midpoint Search
    tol = 0.05; % Fast tolerance for pre-calibration
    maxIter = 6;
    iter = 0;
    
    while (highScale - lowScale) > tol && iter < maxIter
        iter = iter + 1;
        midScale = (lowScale + highScale) / 2;
        [sizeBits, ~, ~] = encodeFcn(midScale);
        
        if sizeBits <= targetBits
            calibratedScale = midScale;
            highScale = midScale; % Fits budget: shrink upper bound
        else
            lowScale = midScale;  % Exceeds budget: increase scale
        end
    end
    
    calibratedScale = max(0.01, min(50.0, calibratedScale));
end
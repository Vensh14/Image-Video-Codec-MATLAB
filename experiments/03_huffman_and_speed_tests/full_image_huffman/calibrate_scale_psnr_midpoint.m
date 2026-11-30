% --- Midpoint Scale Pre-Calibration for PSNR ---
function calibratedScale = calibrate_scale_psnr_midpoint(encodeFcn, targetPSNR)
    % Note: Higher Scale -> Lower Quality (Lower PSNR)
    %       Lower Scale  -> Higher Quality (Higher PSNR)
    
    lowScale  = 0.1;  % High quality bound
    highScale = 5.0;  % Low quality bound
    
    [~, currentPSNR, ~] = encodeFcn(lowScale);
    
    % Step 1: Ensure lowScale can achieve target PSNR
    % (If lowScale PSNR is lower than target, lower the scale even further)
    maxHalvings = 5;
    halving = 0;
    while currentPSNR < targetPSNR && halving < maxHalvings
        highScale = lowScale;
        lowScale  = lowScale / 2;
        [~, currentPSNR, ~] = encodeFcn(lowScale);
        halving = halving + 1;
    end
    
    calibratedScale = lowScale;
    
    % Step 2: Binary Midpoint Search for Target PSNR
    tol = 0.05;
    maxIter = 6;
    iter = 0;
    
    while (highScale - lowScale) > tol && iter < maxIter
        iter = iter + 1;
        midScale = (lowScale + highScale) / 2;
        [~, midPSNR, ~] = encodeFcn(midScale);
        
        if midPSNR >= targetPSNR
            calibratedScale = midScale;
            lowScale = midScale;  % PSNR is high enough: try larger scale (lower quality)
        else
            highScale = midScale; % PSNR too low: try smaller scale (higher quality)
        end
    end
    
    calibratedScale = max(0.01, min(50.0, calibratedScale));
end
% Function definition: pre-calibrates an initial quantization scale factor for a target PSNR quality using semi-log linear interpolation
function calibratedScale = calibrate_scale_psnr_loglinear(encodeFcn, targetPSNR)

    % Define first probe scale factor point s1 = 0.5
    s1 = 0.5; 
    % Evaluate encoding function handle at s1 to obtain PSNR quality psnr1
    [~, psnr1, ~] = encodeFcn(s1);
    
    % Define second probe scale factor point s2 = 3.0
    s2 = 3.0; 
    % Evaluate encoding function handle at s2 to obtain PSNR quality psnr2
    [~, psnr2, ~] = encodeFcn(s2);
    
    % Compute natural logarithms of probe scale values s1 and s2
    logS1 = log(s1); logS2 = log(s2);
    
    % Check if quality response curve is flat between probes to prevent division by zero
    if abs(psnr2 - psnr1) < 1e-4
        % Default calibrated scale to s1 when probe PSNR values are nearly identical
        calibratedScale = s1;
    else
        % Compute distortion-scale slope in semi-log space: d(PSNR) / d(log(Scale))
        slope = (psnr2 - psnr1) / (logS2 - logS1);
        
        % Predict logarithm of scale required to achieve target PSNR via inverse linear interpolation
        logEstS = logS1 + (targetPSNR - psnr1) / slope;
        
        % Exponentiate predicted log scale to obtain calibrated scale value in linear space
        calibratedScale = exp(logEstS);
    end
    
    % Clamp calibrated scale factor within safe operational bounds [0.01, 50.0]
    calibratedScale = max(0.01, min(50.0, calibratedScale));

% End function definition
end
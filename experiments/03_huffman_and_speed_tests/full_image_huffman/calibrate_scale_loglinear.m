% --- Log-Linear Scale Pre-Calibration for Bitrate ---
function calibratedScale = calibrate_scale_loglinear(encodeFcn, targetBits)
    s1 = 0.5; [sz1, ~, ~] = encodeFcn(s1);
    s2 = 3.0; [sz2, ~, ~] = encodeFcn(s2);
    
    % Interpolate in log-log space: log(Size) vs log(Scale)
    logS1 = log(s1); logS2 = log(s2);
    logSz1 = log(double(sz1)); logSz2 = log(double(sz2));
    logTarget = log(double(targetBits));
    
    if abs(logSz2 - logSz1) < 1e-4
        calibratedScale = s1;
    else
        slope = (logSz2 - logSz1) / (logS2 - logS1);
        logEstS = logS1 + (logTarget - logSz1) / slope;
        calibratedScale = exp(logEstS);
    end
    calibratedScale = max(0.01, min(50.0, calibratedScale));
end
% --- Log-Linear Scale Pre-Calibration for PSNR ---
function calibratedScale = calibrate_scale_psnr_loglinear(encodeFcn, targetPSNR)
    s1 = 0.5; [~, psnr1, ~] = encodeFcn(s1);
    s2 = 3.0; [~, psnr2, ~] = encodeFcn(s2);
    
    logS1 = log(s1); logS2 = log(s2);
    
    if abs(psnr2 - psnr1) < 1e-4
        calibratedScale = s1;
    else
        slope = (psnr2 - psnr1) / (logS2 - logS1);
        logEstS = logS1 + (targetPSNR - psnr1) / slope;
        calibratedScale = exp(logEstS);
    end
    calibratedScale = max(0.01, min(50.0, calibratedScale));
end
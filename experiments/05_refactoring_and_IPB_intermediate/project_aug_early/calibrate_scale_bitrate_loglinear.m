% Function definition: pre-calibrates an initial quantization scale factor for a target bit budget using log-log linear interpolation
function calibratedScale = calibrate_scale_bitrate_loglinear(encodeFcn, targetBits)

    % Define first probe scale factor point s1 = 0.5
    s1 = 0.5; 
    % Evaluate encoding function handle at s1 to obtain bit size sz1
    [sz1, ~, ~] = encodeFcn(s1);
    
    % Define second probe scale factor point s2 = 3.0
    s2 = 3.0; 
    % Evaluate encoding function handle at s2 to obtain bit size sz2
    [sz2, ~, ~] = encodeFcn(s2);
    
    % Interpolate in log-log space: log(Size) vs log(Scale)
    % Compute natural logarithms of probe scale values s1 and s2
    logS1 = log(s1); logS2 = log(s2);
    
    % Compute natural logarithms of generated bit sizes sz1 and sz2
    logSz1 = log(double(sz1)); logSz2 = log(double(sz2));
    
    % Compute natural logarithm of the target bit budget
    logTarget = log(double(targetBits));
    
    % Check if bit size response curve is flat between probes to prevent division by zero
    if abs(logSz2 - logSz1) < 1e-4
        % Default calibrated scale to s1 when probe sizes are nearly identical
        calibratedScale = s1;
    else
        % Compute rate-distortion slope in log-log space: d(log(Size)) / d(log(Scale))
        slope = (logSz2 - logSz1) / (logS2 - logS1);
        
        % Predict logarithm of scale required to achieve logTarget bits via inverse linear interpolation
        logEstS = logS1 + (logTarget - logSz1) / slope;
        
        % Exponentiate predicted log scale to obtain calibrated scale value in linear space
        calibratedScale = exp(logEstS);
    end
    
    % Clamp calibrated scale factor within safe operational bounds [0.01, 50.0]
    calibratedScale = max(0.01, min(50.0, calibratedScale));

% End function definition
end
function bestScale = log_linear_scale_search(rgb_Img, targetBits, T)

% Initial scale values
scale1 = 0.001;
scale2 = 0.01;

% Compress using first scale
[bits1, ~] = image_compression_encode_only(rgb_Img, scale1, T);

% Compress using second scale
[bits2, ~] = image_compression_encode_only(rgb_Img, scale2, T);

% Maximum number of iterations
maxIterations = 15;

for iteration = 1:maxIterations

    % Stop if the two compressed sizes are almost equal
    if bits1 == bits2
        break;
    end

    % Take logarithm of scale values
    logScale1 = log(scale1);
    logScale2 = log(scale2);

    % Take logarithm of compressed sizes
    logBits1 = log(bits1);
    logBits2 = log(bits2);

    % Log-linear interpolation
    logTargetScale = logScale1 + ...
        (log(targetBits) - logBits1) * ...
        (logScale2 - logScale1) / ...
        (logBits2 - logBits1);

    % Convert back from log scale
    newScale = exp(logTargetScale);

    % Keep scale inside reasonable range
    newScale = max(0.001, min(50, newScale));

    % Compress using new scale
    [newBits, ~] = ...
        image_compression_encode_only(rgb_Img, newScale, T);

    % Calculate relative bitrate error
    relativeError = abs(newBits - targetBits) / targetBits;

    fprintf('Iteration %2d | Scale: %.6f | Bits: %d | Error: %.2f%%\n', ...
        iteration, newScale, newBits, relativeError*100);

    % Stop if within 1% of target
    if relativeError <= 0.01
        bestScale = newScale;
        return;
    end

    % Update the point that is on the same side of target
    if newBits > targetBits

        scale1 = newScale;
        bits1 = newBits;

    else

        scale2 = newScale;
        bits2 = newBits;

    end
end

% Return final estimated scale
bestScale = newScale;

end
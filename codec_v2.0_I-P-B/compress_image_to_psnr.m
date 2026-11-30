function [bestScale, compressedSize, finalPSNR, reconstructedRGB] = ...
    compress_image_to_psnr(rgb_Img, targetPSNR, T)

% Initial compression scale range
% Smaller scale = less compression = higher PSNR
% Larger scale = more compression = lower PSNR
lowScale  = 0.05;
highScale = 1.0;

% Compress using the initial low scale
[~, ~, lowRGB] = image_compression(rgb_Img, lowScale, T);
lowPSNR = calculate_psnr(rgb_Img, lowRGB);

% Increase scale until PSNR becomes lower than target
maxDoublings = 15;
doubling = 0;

while lowPSNR > targetPSNR && doubling < maxDoublings

    highScale = highScale * 2;

    [~, ~, highRGB] = image_compression(rgb_Img, highScale, T);
    highPSNR = calculate_psnr(rgb_Img, highRGB);

    if highPSNR <= targetPSNR
        break;
    end

    lowScale = highScale;
    lowPSNR = highPSNR;

    doubling = doubling + 1;
end

% Check whether target PSNR was reached
if highPSNR > targetPSNR
    warning('Target PSNR may be unreachable within the scale range.');
end

% Binary-search accuracy
tol = 0.005;

bestScale = highScale;
finalPSNR = highPSNR;
compressedSize = 0;
reconstructedRGB = highRGB;

while (highScale - lowScale) > tol

    % Test middle scale
    midScale = (lowScale + highScale) / 2;

    [sizeBits, ~, midRGB] = ...
        image_compression(rgb_Img, midScale, T);

    midPSNR = calculate_psnr(rgb_Img, midRGB);

    % Store the result closest to target PSNR
    if abs(midPSNR - targetPSNR) < abs(finalPSNR - targetPSNR)

        bestScale = midScale;
        finalPSNR = midPSNR;
        compressedSize = sizeBits;
        reconstructedRGB = midRGB;

    end

    % Larger scale gives lower PSNR
    if midPSNR > targetPSNR

        % Need more compression
        lowScale = midScale;

    else

        % Need less compression
        highScale = midScale;

    end
end

% Display final result
fprintf('\nTarget PSNR Compression\n');
fprintf('Target PSNR     : %.2f dB\n', targetPSNR);
fprintf('Achieved PSNR   : %.2f dB\n', finalPSNR);
fprintf('Selected Scale  : %.4f\n', bestScale);
fprintf('Compressed Size : %d bits\n', compressedSize);

end

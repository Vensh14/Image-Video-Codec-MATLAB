function psnrVal = calculate_psnr(originalImage, reconstructedImage)

% Convert images to double for calculation
originalImage = double(originalImage);
reconstructedImage = double(reconstructedImage);

% Calculate total number of pixels
N = numel(originalImage);

% Calculate MSE using the equation:
% MSE = (1/N) * sum[(Original - Reconstructed)^2]
mseVal = sum((originalImage(:) - reconstructedImage(:)).^2) / N;

% Maximum possible pixel value for an 8-bit image
MAX = 255;

% Calculate PSNR using:
% PSNR = 10 * log10(MAX^2 / MSE)
if mseVal == 0
    psnrVal = Inf;
else
    psnrVal = 10 * log10((MAX^2) / mseVal);
end

end

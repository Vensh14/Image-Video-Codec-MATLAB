function maeValue = calculate_mae(originalImage, reconstructedImage)

% Convert images to double for calculation
originalImage = double(originalImage);
reconstructedImage = double(reconstructedImage);

% Calculate total number of pixels
N = numel(originalImage);

% Calculate absolute error for every pixel
absoluteError = abs(originalImage - reconstructedImage);

% Calculate MAE using the equation:
% MAE = (1/N) * sum(|Original - Reconstructed|)
maeValue = sum(absoluteError(:)) / N;

end

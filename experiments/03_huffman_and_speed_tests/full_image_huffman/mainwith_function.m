clear; clc; close all;

% Ask user to upload the image and allow user to upload from folder (Access to folder and select)
% If user says "Y", it shows folder to select image
% if user says "N", it will show "Image upload required" 
% anything else, it will show "Invalid entry"
while true
    choiceStr = input('Do you want to upload a colour image? (Y/N): ', 's');
    if strcmpi(choiceStr, 'y')
        [filename, pathname] = uigetfile({'*.png;*.jpg;*.jpeg;*.bmp;*.tif', 'Image Files (*.png, *.jpg, *.bmp)'}, 'Select Colour Source Image');
        if isequal(filename,0) || isequal(pathname,0)
            fprintf('No file selected. Please try again.\n');
        else
            fullImagePath = fullfile(pathname, filename);
            break;
        end
    elseif strcmpi(choiceStr, 'n')
        fprintf('Image upload required to process.\n');
    else
        fprintf('Invalid entry. Please type Y or N.\n');
    end
end

% Read image to matrix 
rgb_Img = imread(fullImagePath);
if size(rgb_Img, 3) < 3
    error('Selected image is grayscale. Please upload a true color image (RGB).');
end

fprintf('\nSuccessfully selected colour image.\n');


% Convert RGB to YCbCr
ycbcr_Img = rgb2ycbcr(rgb_Img);

% Original image size
[originalRows, originalCols, ~] = size(ycbcr_Img);
fprintf("Original image size: %d x %d\n", originalRows, originalCols);

%{
% Quality input
disp("Select Compression Quality")
disp("1. Low Quality (High Compression)")
disp("2. Medium Quality")
disp("3. High Quality (Low Compression)")

choice = input("Enter your choice: ");

switch choice

    case 1
        % Low quality -> more compression
        scale = 10.0;
    case 2
        % Medium quality
        scale = 5.0;
    case 3
        % High quality -> less compression
        scale = 1.0;
    otherwise
        error("Invalid selection");

end
%}

T = dctmtx(8);
target_bitrate = 718000;

[bestScale, compressedSize, psnr_val, reconstructedRGB] = compress_to_bitrate(rgb_Img, target_bitrate, T);
fprintf('Scale: %.4f | Size: %d bits | PSNR: %.2f dB\n', bestScale, compressedSize, psnr_val);

%[compressedSize, psnr_val, reconstructedRGB] = image_compression(rgb_Img, scale, T);

%% Display Original and Reconstructed Image

figure;

subplot(1,2,1);
imshow(rgb_Img);
title('Original Image');

subplot(1,2,2);
imshow(reconstructedRGB);
title('Reconstructed Image');

% Original image size in bytes
originalSize = numel(rgb_Img) * 8;   % bits

% Compression ratio
compressionRatio = originalSize / compressedSize;

fprintf("Original size: %.2f bits\n", originalSize);
fprintf("Compressed size: %.2f bits\n", compressedSize);
fprintf("Compression Ratio: %.2f\n", compressionRatio);
%fprintf("Best PSNR = %.2f dB\n", psnr_val)


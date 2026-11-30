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

% Separate channels
Y  = ycbcr_Img(:,:,1);
Cb = ycbcr_Img(:,:,2);
Cr = ycbcr_Img(:,:,3);

% Pad each channel to a multiple of 8
Y  = padarray(Y,  [mod(8-mod(size(Y,1),8),8),  mod(8-mod(size(Y,2),8),8)],  'replicate', 'post');
Cb = padarray(Cb, [mod(8-mod(size(Cb,1),8),8), mod(8-mod(size(Cb,2),8),8)], 'replicate', 'post');
Cr = padarray(Cr, [mod(8-mod(size(Cr,1),8),8), mod(8-mod(size(Cr,2),8),8)], 'replicate', 'post');

% Padded image size
[paddedRows, paddedCols] = size(Y);
fprintf("Padded image size: %d x %d\n", paddedRows, paddedCols);

% Calculate number of 8x8 blocks
blocksRow = paddedRows / 8;
blocksCol = paddedCols / 8;

totalBlocks = blocksRow * blocksCol;

Q = 5;

% Process each 8x8 block
for row = 1:8:size(Y,1)
    for col = 1:8:size(Y,2)

        % Extract 8x8 blocks
        Y_block  = Y(row:row+7, col:col+7);
        Cb_block = Cb(row:row+7, col:col+7);
        Cr_block = Cr(row:row+7, col:col+7);

        % Encode each block
        [encoded_Y, dict_Y] = encode_process(Y_block, Q);
        [encoded_Cb, dict_Cb] = encode_process(Cb_block, Q);
        [encoded_Cr, dict_Cr] = encode_process(Cr_block, Q);

        % Decode each block
        decoded_Y  = decode_process(encoded_Y, dict_Y, Q);
        decoded_Cb = decode_process(encoded_Cb, dict_Cb, Q);
        decoded_Cr = decode_process(encoded_Cr, dict_Cr, Q);


        Y_reconstructed(row:row+7,col:col+7) = decoded_Y;
        Cb_reconstructed(row:row+7,col:col+7) = decoded_Cb;
        Cr_reconstructed(row:row+7,col:col+7) = decoded_Cr;

    end
end

reconstructedYCbCr(:,:,1)=Y_reconstructed;
reconstructedYCbCr(:,:,2)=Cb_reconstructed;
reconstructedYCbCr(:,:,3)=Cr_reconstructed;

reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));

%% Display Original and Reconstructed Image

figure;

subplot(1,2,1);
imshow(rgb_Img);
title('Original Image');

subplot(1,2,2);
imshow(reconstructedRGB);
title('Reconstructed Image');

%% Compression Ratio Calculation

% Original image size in bytes
originalSize = numel(rgb_Img) * 8;   % bits

% Compressed size estimation
compressedSize = 0;

% Add size of all Huffman encoded blocks
for i = 1:length(encoded_data)
    compressedSize = compressedSize + length(encoded_data{i});
end

% Compression ratio
compressionRatio = originalSize / compressedSize;

fprintf("Original size: %.2f bits\n", originalSize);
fprintf("Compressed size: %.2f bits\n", compressedSize);
fprintf("Compression Ratio: %.2f\n", compressionRatio);
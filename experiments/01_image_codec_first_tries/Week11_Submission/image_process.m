clear; clc; close all;

compressor = ImageCompression();        % importing ImageCompression code file (Collection of functions)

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
rgbImg = imread(fullImagePath);
if size(rgbImg, 3) < 3
    error('Selected image is grayscale. Please upload a true color image (RGB).');
end

fprintf('\nSuccessfully selected colour image.\n');

% Convert RGB Image to YCbCr
ycbcrImg = rgb2ycbcr(rgbImg);

% Ask user to select Quality
fprintf('\nSelect the number of quality you need:\n');
fprintf('1. Low Quality\n');
fprintf('2. Medium Quality\n');
fprintf('3. High Quality\n');

while true
    quality_Choice = input('Enter choice (1/2/3): ', 's');
    if strcmp(quality_Choice, '1')
        qualityMode = 'low'; break;
    elseif strcmp(quality_Choice, '2')
        qualityMode = 'medium'; break;
    elseif strcmp(quality_Choice, '3')
        qualityMode = 'high'; break;
    else
        fprintf('Invalid Input. Choose 1, 2, or 3.\n');
    end
end

% Calculate the 8x8 step-size divisor tables for the selected quality level.
% False handles the Luminance (Y) matrix; True handles Chrominance (Cb/Cr) color data.
% QMatrix indicates the matrix used for Quantization
qMatrix_Y = compressor.getQMatrix(qualityMode, false); % Y matrix
qMatrix_C = compressor.getQMatrix(qualityMode, true);  % Cb/Cr matrix

% Save original dimensions and replicate edge pixels so the total height 
% and width become perfectly divisible by 8 (required for 8x8 block DCT).
% this is used for dividing 8x8 blocks (if height or width of image does not divisible by 8 it padded additional elements to make divisible by 8)
[paddedImg, origH, origW] = compressor.padImage(ycbcrImg);
[padH, padW, ~] = size(paddedImg);

% Create an empty black image array to store reconstructed pixels,
% and set the compressed file bit-counter to 0 before the loops start.
reconstructedPadded = zeros(size(paddedImg), 'uint8');
totalEncodedBits = 0;

% Loop for process the step by step operations to Y, Cr, Cb
for channel = 1:3
    % Assign correct quantization matrix according to component type
    if channel == 1
        currentQMatrix = qMatrix_Y;     % for Y channel matrix corresponding to Luminance
    else
        currentQMatrix = qMatrix_C;     % for other channels matrix corresponding to Crominance
    end
    
    % Block processing loops (8x8 blocks shift parameters)
    for r = 1:8:padH
        for c = 1:8:padW
            % Extract the current 8x8 block from the active channel
            block = paddedImg(r:r+7, c:c+7, channel);
            
            % Step 1: Apply 2D DCT
            dctBlock = compressor.forwardDct2D(block);

            % Step 2: Quantization
            quantizedBlock = compressor.quantize(dctBlock, currentQMatrix);

            % Step 3: Zigzag scan
            zigzagVector = compressor.zigzagScan(quantizedBlock);

            % Step 4: runlength encode
            rleStream = compressor.runLengthEncode(zigzagVector);
            
            % % Step 5: Huffman Bit Calculation (Simulation)
            % Calculates exactly how many binary bits the Huffman encoder *would* % generate for this block. Used to track total size against our 314 kbps budget.
            totalEncodedBits = totalEncodedBits + compressor.simulateHuffmanSize(rleStream);
            
            % Step 6: Decode Data Structure
            % Since we simulate the bitstream size to avoid writing raw binary bits, 
            % this RLE decoder acts as our primary decompression engine. It perfectly 
            % unpacks the zero sequences back into the 64-element frequency vector.
            recoveredVector = compressor.runLengthDecode(rleStream);

            % Step 7: inverse zigzag scan
            dequantizedBlock = compressor.inverseZigzag(recoveredVector);

            % Step 8: dequantize
            reconDctBlock = compressor.dequantize(dequantizedBlock, currentQMatrix);

            % Step 9: IDCT
            reconstructedBlock = compressor.inverseDct2D(reconDctBlock);
            
            % Rebuild processing channel frame layout structure
            reconstructedPadded(r:r+7, c:c+7, channel) = reconstructedBlock;
        end
    end
end

% Remove padded elements to form same size
finalYCbCrReconstructed = reconstructedPadded(1:origH, 1:origW, :);

% Reverse Colour Transformation conversion back to normal RGB space standard format
finalRGBReconstructed = ycbcr2rgb(finalYCbCrReconstructed);

% Calculate Compression ratio 
originalRawBits = origH * origW * 3 * 8; % 3 channels, 8 bits per sample
compressionRatio = originalRawBits / max(totalEncodedBits, 1);

% Color PSNR calculation (average MSE over all 3 colour channels)
mse_total = 0;
for channel = 1:3
    mse_total = mse_total + mean((double(rgbImg(:,:,channel)) - double(finalRGBReconstructed(:,:,channel))).^2, 'all');
end
avg_mse = mse_total / 3;

if avg_mse == 0
    psnrValue = Inf;
else
    psnrValue = 20 * log10(255 / sqrt(avg_mse));
end

% Display Results
fprintf('\nResults:\n');
fprintf('Selected Quality Profile     : %s\n', upper(qualityMode));
fprintf('Original Size (Bits)     : %s\n', num2str(originalRawBits));
fprintf('Estimated Compressed (Bits)  : %s\n', num2str(totalEncodedBits));
fprintf('Calculated Compression Ratio : %.2f:1\n', compressionRatio);
fprintf('Color Image Composite PSNR   : %.2f dB\n', psnrValue);

% Graphing subplots visuals metrics window output displays
figure('Name', 'Custom Colour Compression Evaluation Dashboard', 'NumberTitle', 'off');

% Subplot of original image and reconstructed image to compare compression
subplot(1,2,1);
imshow(rgbImg);
title('Original Colour Image');

subplot(1,2,2);
imshow(finalRGBReconstructed);
title(sprintf('Reconstructed Colour Image\nCR: %.2f:1 | PSNR: %.2f dB', compressionRatio, psnrValue));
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

%Q = 20;

Q_Y_base = [
16 11 10 16 24 40 51 61;
12 12 14 19 26 58 60 55;
14 13 16 24 40 57 69 56;
14 17 22 29 51 87 80 62;
18 22 37 56 68 109 103 77;
24 35 55 64 81 104 113 92;
49 64 78 87 103 121 120 101;
72 92 95 98 112 100 103 99
];

Q_C_base = [
17 18 24 47 99 99 99 99;
18 21 26 66 99 99 99 99;
24 26 56 99 99 99 99 99;
47 66 99 99 99 99 99 99;
99 99 99 99 99 99 99 99;
99 99 99 99 99 99 99 99;
99 99 99 99 99 99 99 99;
99 99 99 99 99 99 99 99
];

Q_Y = Q_Y_base*scale;
Q_C = Q_C_base*scale;

%{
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
%}

%% ================= Initialization =================

numBlocks = (size(Y,1)/8) * (size(Y,2)/8);

all_rle_Y  = cell(numBlocks,1);
all_rle_Cb = cell(numBlocks,1);
all_rle_Cr = cell(numBlocks,1);

rle_lengths_Y  = zeros(numBlocks,1);
rle_lengths_Cb = zeros(numBlocks,1);
rle_lengths_Cr = zeros(numBlocks,1);

blockIndex = 1;


%% ================= Encoding =================
T = dctmtx(8);

for row = 1:8:size(Y,1)
    for col = 1:8:size(Y,2)

        % Extract 8x8 blocks
        Y_block  = Y(row:row+7, col:col+7);
        Cb_block = Cb(row:row+7, col:col+7);
        Cr_block = Cr(row:row+7, col:col+7);

        % DCT -> Quantization -> Zigzag -> RLE
        rle_Y  = encode_process(Y_block, Q_Y, T);
        rle_Cb = encode_process(Cb_block, Q_C, T);
        rle_Cr = encode_process(Cr_block, Q_C, T);

        % Store RLE matrices in cells
        all_rle_Y{blockIndex}  = rle_Y;
        all_rle_Cb{blockIndex} = rle_Cb;
        all_rle_Cr{blockIndex} = rle_Cr;

        % Store number of RLE pairs for each block
        rle_lengths_Y(blockIndex)  = size(rle_Y,1);
        rle_lengths_Cb(blockIndex) = size(rle_Cb,1);
        rle_lengths_Cr(blockIndex) = size(rle_Cr,1);

        blockIndex = blockIndex + 1;

    end
end

% Combine all block RLEs
all_rle_Y  = vertcat(all_rle_Y{:});
all_rle_Cb = vertcat(all_rle_Cb{:});
all_rle_Cr = vertcat(all_rle_Cr{:});



%% ================= Huffman Encoding =================

% -------- Y Channel --------

value_Y = all_rle_Y(:,1);
count_Y = all_rle_Y(:,2);

unique_symbols = unique(value_Y);

probabilities = histcounts(value_Y,...
    [unique_symbols; max(unique_symbols)+1]);

probabilities = probabilities / length(value_Y);

dict_Y = huffmandict(unique_symbols, probabilities);

encoded_data_Y = fast_huffman_encode(value_Y, dict_Y);


% -------- Cb Channel --------

value_Cb = all_rle_Cb(:,1);
count_Cb = all_rle_Cb(:,2);

unique_symbols = unique(value_Cb);

probabilities = histcounts(value_Cb,...
    [unique_symbols; max(unique_symbols)+1]);

probabilities = probabilities / length(value_Cb);

dict_Cb = huffmandict(unique_symbols, probabilities);

encoded_data_Cb = fast_huffman_encode(value_Cb, dict_Cb);


% -------- Cr Channel --------

value_Cr = all_rle_Cr(:,1);
count_Cr = all_rle_Cr(:,2);

unique_symbols = unique(value_Cr);

probabilities = histcounts(value_Cr,...
    [unique_symbols; max(unique_symbols)+1]);

probabilities = probabilities / length(value_Cr);

dict_Cr = huffmandict(unique_symbols, probabilities);

encoded_data_Cr = fast_huffman_encode(value_Cr, dict_Cr);


%% ================= Compression Size =================

compressedSize = length(encoded_data_Y)+...
                 length(encoded_data_Cb)+...
                 length(encoded_data_Cr);


%% ================= Store Compressed Data =================

compressedData.Y = encoded_data_Y;
compressedData.Cb = encoded_data_Cb;
compressedData.Cr = encoded_data_Cr;

% Store counts
compressedData.count_Y = count_Y;
compressedData.count_Cb = count_Cb;
compressedData.count_Cr = count_Cr;

% Store Huffman dictionaries
compressedData.dict_Y = dict_Y;
compressedData.dict_Cb = dict_Cb;
compressedData.dict_Cr = dict_Cr;

% Store block information
compressedData.rle_lengths_Y = rle_lengths_Y;
compressedData.rle_lengths_Cb = rle_lengths_Cb;
compressedData.rle_lengths_Cr = rle_lengths_Cr;

compressedData.image_size = size(Y);

save('compressedImage.mat','compressedData');


%% ================= Decode =================

load('compressedImage.mat');


% Huffman Decode values

[table_Y, lenTable_Y, maxLen_Y] = build_huffman_table(compressedData.dict_Y);
value_Y = fast_huffman_decode(compressedData.Y, table_Y, lenTable_Y, maxLen_Y, numel(compressedData.count_Y));
[table_Cb, lenTable_Cb, maxLen_Cb] = build_huffman_table(compressedData.dict_Cb);
value_Cb = fast_huffman_decode(compressedData.Cb, table_Cb, lenTable_Cb, maxLen_Cb, numel(compressedData.count_Cb));
[table_Cr, lenTable_Cr, maxLen_Cr] = build_huffman_table(compressedData.dict_Cr);
value_Cr = fast_huffman_decode(compressedData.Cr, table_Cr, lenTable_Cr, maxLen_Cr, numel(compressedData.count_Cr));


% Rebuild RLE [Value Count]

rle_Y = [value_Y(:), compressedData.count_Y(:)];
rle_Cb = [value_Cb(:), compressedData.count_Cb(:)];
rle_Cr = [value_Cr(:), compressedData.count_Cr(:)];



%% ================= Block Reconstruction =================

index_Y = 1;
index_Cb = 1;
index_Cr = 1;

blockIndex = 1;

Y_reconstructed  = zeros(size(Y));
Cb_reconstructed = zeros(size(Cb));
Cr_reconstructed = zeros(size(Cr));

for row = 1:8:size(Y,1)

    for col = 1:8:size(Y,2)

        nY  = compressedData.rle_lengths_Y(blockIndex);
        nCb = compressedData.rle_lengths_Cb(blockIndex);
        nCr = compressedData.rle_lengths_Cr(blockIndex);

        block_rle_Y = rle_Y(index_Y:index_Y+nY-1,:);
        block_rle_Cb = rle_Cb(index_Cb:index_Cb+nCb-1,:);
        block_rle_Cr = rle_Cr(index_Cr:index_Cr+nCr-1,:);

        % RLE Decode -> Reverse Zigzag -> Dequantize -> IDCT
        decoded_Y = decode_process(block_rle_Y, Q_Y, T);
        decoded_Cb = decode_process(block_rle_Cb, Q_C, T);
        decoded_Cr = decode_process(block_rle_Cr, Q_C, T);

        % Put block back
        Y_reconstructed(row:row+7,col:col+7)=decoded_Y;
        Cb_reconstructed(row:row+7,col:col+7)=decoded_Cb;
        Cr_reconstructed(row:row+7,col:col+7)=decoded_Cr;

        index_Y = index_Y+nY;
        index_Cb = index_Cb+nCb;
        index_Cr = index_Cr+nCr;

        blockIndex = blockIndex+1;

    end

end



%% ================= Convert Back RGB =================

reconstructedYCbCr(:,:,1)=Y_reconstructed;
reconstructedYCbCr(:,:,2)=Cb_reconstructed;
reconstructedYCbCr(:,:,3)=Cr_reconstructed;

reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);

psnr_val = psnr(uint8(reconstructedRGB), uint8(rgb_Img));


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
%compressedSize = 0;

%{
% Add size of all Huffman encoded blocks
for i = 1:length(encoded_data)
    compressedSize = compressedSize + length(encoded_data{i});
end
%}

% Compression ratio
compressionRatio = originalSize / compressedSize;

fprintf("Original size: %.2f bits\n", originalSize);
fprintf("Compressed size: %.2f bits\n", compressedSize);
fprintf("Compression Ratio: %.2f\n", compressionRatio);
%fprintf("Best PSNR = %.2f dB\n", psnr_val)

% Load your compressed data first if it's not already in the workspace
load('compressedImage.mat');

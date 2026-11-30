clear; clc; close all;

compressor = image_compression();

% ----------------------------------------------------
% INTERACTIVE USER LOOP: IMAGE SELECTION
% ----------------------------------------------------
while true
    user_choice = input('Do you need to select image (Y/N): ', 's');
    if upper(user_choice) == "Y"
        [file, path] = uigetfile({'*.jpg;*.jpeg;*.png;*.bmp;*.tif', 'Image Files'});
        if isequal(file, 0)
            disp('No image chosen. Please try again.');
            continue;
        else
            img_path = fullfile(path, file);
            img = imread(img_path);
            break;
        end
    elseif upper(user_choice) == "N"
        disp('You must select an image to proceed.');
    else
        disp('Invalid input. Please enter Y or N.');
    end
end

if size(img, 3) ~= 3
    error('Please select a 3-channel color image (RGB).');
end

% ----------------------------------------------------
% INTERACTIVE USER LOOP: QUALITY SELECTION MENU
% ----------------------------------------------------
fprintf('\nSelect Reconstruction Quality Level:\n');
fprintf('1. Low Quality (Scalar Q = 20)\n');
fprintf('2. Medium Quality (Scalar Q = 10)\n');
fprintf('3. High Quality (Scalar Q = 2)\n');

while true
    quality_choice = input('Enter choice (1, 2, or 3): ');
    if ismember(quality_choice, [1, 2, 3])
        break;
    else
        disp('Invalid choice. Please enter 1, 2, or 3.');
    end
end

% Set the active uniform scalar scalar Q factors based on option select
switch quality_choice
    case 1
        Q_luma_active = 20;
        Q_chroma_active = 20;
        quality_label = 'Low Quality (Scalar)';
    case 2
        Q_luma_active = 10;
        Q_chroma_active = 10;
        quality_label = 'Medium Quality (Scalar)';
    case 3
        Q_luma_active = 2;
        Q_chroma_active = 2;
        quality_label = 'High Quality (Scalar)';
end

% ----------------------------------------------------
% COMMENTED OUT CODES FOR 8x8 MATRIX MODE
% ----------------------------------------------------
%{
% To switch back to matrix mode, uncomment this block and comment out the switch block above.
Q_luma_base = [16 11 10 16 24  40  51  61;
               12 12 14 19 26  58  60  55;
               14 13 16 24 40  57  69  56;
               14 17 22 29 51  87  80  62;
               18 22 37 56 68  109 103 77;
               24 35 55 64 81  104 113 92;
               49 64 78 87 103 121 120 101;
               72 92 95 98 112 100 103 99];

Q_chroma_base = [17 18 24 47 99 99 99 99;
                 18 21 26 66 99 99 99 99;
                 24 26 56 99 99 99 99 99;
                 47 66 99 99 99 99 99 99;
                 99 99 99 99 99 99 99 99;
                 99 99 99 99 99 99 99 99;
                 99 99 99 99 99 99 99 99;
                 99 99 99 99 99 99 99 99];

% Change Scale Factor S here to scale the matrix profile
S_scale = 1.0; 
Q_luma_active   = max(1, floor(Q_luma_base * S_scale));
Q_chroma_active = max(1, floor(Q_chroma_base * S_scale));
quality_label = ['Matrix Profile Mode (S = ', num2str(S_scale), ')'];
%}

% ----------------------------------------------------
% PRE-PROCESSING & PADDING
% ----------------------------------------------------
ycbcr = rgb2ycbcr(img);
Y  = double(ycbcr(:,:,1));
Cb = double(ycbcr(:,:,2));
Cr = double(ycbcr(:,:,3));

[orig_H, orig_W] = size(Y);
total_uncompressed_bits = orig_H * orig_W * 3 * 8;

pad_H = mod(8 - mod(orig_H, 8), 8);
pad_W = mod(8 - mod(orig_W, 8), 8);

if pad_H > 0 || pad_W > 0
    Y  = padarray(Y,  [pad_H, pad_W], 'replicate', 'post');
    Cb = padarray(Cb, [pad_H, pad_W], 'replicate', 'post');
    Cr = padarray(Cr, [pad_H, pad_W], 'replicate', 'post');
end

[new_H, new_W] = size(Y);
blocks_row = new_H / 8;
blocks_col = new_W / 8;

fprintf('\nImage size: %dx%d (Padded to %dx%d)\n', orig_H, orig_W, new_H, new_W);

% ----------------------------------------------------
% FORWARD COMPRESSION PIPELINE
% ----------------------------------------------------
disp('Running forward compression pipeline...');
tic;

channels = {Y, Cb, Cr};
saved_bits = cell(1, 3);
saved_dicts = cell(1, 3);
total_compressed_bits = 0;

for ch = 1:3
    if ch == 1
        active_Q = Q_luma_active;
    else
        active_Q = Q_chroma_active;
    end
    
    rle_stream = compressor.fast_forward_pipeline(channels{ch}, active_Q);
    [h_bits, h_dict] = compressor.global_huffman_encode(rle_stream);
    
    total_compressed_bits = total_compressed_bits + numel(h_bits);
    saved_bits{ch} = h_bits;
    saved_dicts{ch} = h_dict;
end

% ----------------------------------------------------
% REVERSE DECOMPRESSION PIPELINE
% ----------------------------------------------------
disp('Running reverse decompression pipeline...');
recon_channels = cell(1, 3);

for ch = 1:3
    if ch == 1
        active_Q = Q_luma_active;
    else
        active_Q = Q_chroma_active;
    end
    
    rle_decoded = compressor.global_huffman_decode(saved_bits{ch}, saved_dicts{ch});
    recon_channels{ch} = compressor.fast_reverse_pipeline(rle_decoded, active_Q, blocks_row, blocks_col);
end

processing_time = toc;
fprintf('Pipeline executed successfully in %.4f seconds.\n\n', processing_time);

% ----------------------------------------------------
% POST-PROCESSING METRIC ANALYSIS
% ----------------------------------------------------
Y_final  = recon_channels{1}(1:orig_H, 1:orig_W);
Cb_final = recon_channels{2}(1:orig_H, 1:orig_W);
Cr_final = recon_channels{3}(1:orig_H, 1:orig_W);

ycbcr_reconstructed = cat(3, Y_final, Cb_final, Cr_final);
rgb_reconstructed = ycbcr2rgb(ycbcr_reconstructed);

actual_CR = total_uncompressed_bits / total_compressed_bits;
actual_kbps = total_compressed_bits / 1000;

mse_val = mean((double(img(:)) - double(rgb_reconstructed(:))).^2);
if mse_val == 0
    psnr_val = Inf;
else
    psnr_val = 10 * log10((255^2) / mse_val);
end
ssim_val = ssim(rgb_reconstructed, img);

fprintf('============ FIXED CORES SYSTEM REPORT ============\n');
fprintf('Selected Configuration       : %s\n', quality_label);
fprintf('Total Compressed Stream Bits : %d bits\n', total_compressed_bits);
fprintf('Equivalent Transmission Size : %.2f kbps\n', actual_kbps);
fprintf('Compression Ratio (CR)       : %.2f : 1\n', actual_CR);
fprintf('Output Reconstructed PSNR    : %.2f dB\n', psnr_val);
fprintf('Structural SSIM Quality Score: %.4f\n', ssim_val);
fprintf('===================================================\n');

figure('Name', 'Scalar vs Matrix Evaluation Bench');
subplot(1,2,1); imshow(img); title('Original Input Image');
subplot(1,2,2); imshow(rgb_reconstructed); title(['Reconstructed (', quality_label, ')']);
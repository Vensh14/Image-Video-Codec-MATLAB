clear; clc; close all;
addpath('I:\EEE\SEM_6\Vide_codec_Project\Image_huffman_for_full_image_try');
 
%% Load video and get frames first
[filename, pathname] = uigetfile({'*.mp4;*.avi;*.mov', 'Video Files'}, 'Select a video');
if isequal(filename,0)
    error('No file selected.');
end
fullVideoPath = fullfile(pathname, filename);
 
vidReader = VideoReader(fullVideoPath);
frames = {};
frameIndex = 1;
while hasFrame(vidReader) && frameIndex <= 3   % only need 1 frame for this test
    frames{frameIndex} = readFrame(vidReader);
    frameIndex = frameIndex + 1;
end
 
fprintf('Loaded %d frame(s) for testing.\n', frameIndex-1);
 
% Use one real frame to test on
testImg = frames{1};
 
T = dctmtx(8);
scale = 5;
 
%% Old method: raw-block DCT (no prediction)
[size_old, psnr_old, recon_old] = image_compression_sub(testImg, scale, T);
fprintf('OLD (no intra prediction): %d bits, PSNR %.2f dB\n', size_old, psnr_old);
 
%% New method: intra prediction
[size_new, psnr_new, recon_new] = image_compression_intra(testImg, scale, T);
fprintf('NEW (with intra prediction): %d bits, PSNR %.2f dB\n', size_new, psnr_new);
 
%% Compare
fprintf('\nBit savings: %.1f%%\n', 100*(size_old - size_new)/size_old);
 
figure;
subplot(1,3,1); imshow(testImg); title('Original');
subplot(1,3,2); imshow(recon_old); title(sprintf('Old (%.1fdB)', psnr_old));
subplot(1,3,3); imshow(recon_new); title(sprintf('Intra (%.1fdB)', psnr_new));
 

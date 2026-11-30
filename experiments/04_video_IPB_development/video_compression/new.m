clear; clc; close all; % Clear workspace, command window, and close figures
addpath('I:\EEE\SEM_6\Vide_codec_Project\Image_huffman_for_full_image_try'); % Custom codec search path

%% Step 1: Select Video File
[filename, pathname] = uigetfile({'*.mp4;*.avi;*.mov', 'Video Files'}, 'Select a video');
if isequal(filename,0)
    error('No file selected.');
end
fullVideoPath = fullfile(pathname, filename);

%% Step 2: Read Video into Frames
vidReader = VideoReader(fullVideoPath);
frameRate = vidReader.FrameRate;
tic;
frames = {};
frameIndex = 1;
while hasFrame(vidReader)
    frames{frameIndex} = readFrame(vidReader);
    frameIndex = frameIndex + 1;
end
numFrames = frameIndex - 1;
fprintf('Total frames read: %d\n', numFrames);

%% Step 3: GOP Pattern Setup & Assignment
GOP = 18;
refSpacing = 6;
frameTypes = cell(numFrames,1);
for i = 1:numFrames
    posInGOP = mod(i-1, GOP);
    if posInGOP == 0
        frameTypes{i} = 'I';
    elseif mod(posInGOP, refSpacing) == 0
        frameTypes{i} = 'P';
    else
        frameTypes{i} = 'B';
    end
end

%% Step 4: Frame Classification & Trailing B-Frame Fix
refFrameIdx = [];
bFrameIdx = [];
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'I') || strcmp(frameTypes{i}, 'P')
        refFrameIdx(end+1) = i;
    else
        bFrameIdx(end+1) = i;
    end
end

% Reclassify trailing B-frames that lack future reference frames to P-frames
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'B')
        futureCandidates = refFrameIdx(refFrameIdx > i);
        if isempty(futureCandidates)
            frameTypes{i} = 'P';
        end
    end
end

% Finalize frame classification lists
refFrameIdx = [];
bFrameIdx = [];
iFrameIdx = [];
pFrameIdx = [];
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'I')
        iFrameIdx(end+1) = i;
        refFrameIdx(end+1) = i;
    elseif strcmp(frameTypes{i}, 'P')
        pFrameIdx(end+1) = i;
        refFrameIdx(end+1) = i;
    else
        bFrameIdx(end+1) = i;
    end
end
numI = length(iFrameIdx);
numP = length(pFrameIdx);
numB = length(bFrameIdx);

%% Step 5: Map Past and Future References for B-Frames
bFramePastRef = zeros(numB, 1);
bFrameFutureRef = zeros(numB, 1);
for k = 1:numB
    bIdx = bFrameIdx(k);
    pastCandidates = refFrameIdx(refFrameIdx < bIdx);
    bFramePastRef(k) = pastCandidates(end);
    futureCandidates = refFrameIdx(refFrameIdx > bIdx);
    bFrameFutureRef(k) = futureCandidates(1);
end

%% Step 6: Target PSNR & Budget Math
T = dctmtx(8);
blockSize = 16;
searchRange = 8;

targetPSNR_Base = input('Enter desired baseline target PSNR in dB (e.g., 35): ');

% Relative PSNR targets across frame types
targetPSNR_I = targetPSNR_Base + 1.0; 
targetPSNR_P = targetPSNR_Base;       
targetPSNR_B = targetPSNR_Base - 1.0; 

% Uncompressed Frame Size Metrics
originalBitsPerFrame = numel(frames{1}) * 8; 
totalOriginalBits = originalBitsPerFrame * numFrames;

%% Step 7: Print Video Structure & Setup Summary
fprintf('\n==================================================\n');
fprintf('               VIDEO STRUCTURE SUMMARY            \n');
fprintf('==================================================\n');
fprintf('Total Frames Read       : %d\n', numFrames);
fprintf('Uncompressed Frame Size : %d bits (%.2f KB)\n', originalBitsPerFrame, originalBitsPerFrame / 8192);
fprintf('Total Uncompressed Size : %.2f MB\n', totalOriginalBits / (8 * 1024 * 1024));
fprintf('--------------------------------------------------\n');
fprintf('Frame Counts            : I = %d | P = %d | B = %d\n', numI, numP, numB);
fprintf('Target Base PSNR        : %.2f dB\n', targetPSNR_Base);
fprintf('  -> I-Frame PSNR Target: %.2f dB\n', targetPSNR_I);
fprintf('  -> P-Frame PSNR Target: %.2f dB\n', targetPSNR_P);
fprintf('  -> B-Frame PSNR Target: %.2f dB\n', targetPSNR_B);
fprintf('==================================================\n\n');

%% Step 8: Calibrate Scale via PSNR Convergence
fprintf('--- PASS 1: PSNR Calibration for Scales ---\n');

tolPSNR = 0.1; 
maxIter = 30;  

% ----------------------------------------------------
% 1. Calibrate I-Frame Scale for Target PSNR
% ----------------------------------------------------
sampleI = iFrameIdx(1);
lowScale = 0.01; highScale = 100.0; bestIScale = 10.0;
iter = 0; errI = Inf;

while errI > tolPSNR && iter < maxIter
    iter = iter + 1;
    midScale = (lowScale + highScale) / 2;
    [~, currentPSNR, ~] = image_compression_intra(frames{sampleI}, midScale, T);
    
    errI = abs(currentPSNR - targetPSNR_I);
    bestIScale = midScale;
    
    if currentPSNR > targetPSNR_I
        lowScale = midScale;  
    else
        highScale = midScale; 
    end
end
fprintf('  [I-Scale Calibrated] Scale: %.4f | Achieved PSNR: %.2f dB | Target: %.2f dB (%d iters)\n', ...
    bestIScale, currentPSNR, targetPSNR_I, iter);

% ----------------------------------------------------
% 2. Calibrate P-Frame Scale for Target PSNR
% ----------------------------------------------------
sampleP = pFrameIdx(1);
refIdxPos = find(refFrameIdx == sampleP);
[~, ~, sampleI_recon] = image_compression_intra(frames{refFrameIdx(refIdxPos - 1)}, bestIScale, T);

lowScale = 0.01; highScale = 100.0; bestPScale = 10.0;
iter = 0; errP = Inf;

while errP > tolPSNR && iter < maxIter
    iter = iter + 1;
    midScale = (lowScale + highScale) / 2;
    [~, currentPSNR, ~] = compress_p_frame(frames{sampleP}, sampleI_recon, midScale, T, blockSize, searchRange);
    
    errP = abs(currentPSNR - targetPSNR_P);
    bestPScale = midScale;
    
    if currentPSNR > targetPSNR_P
        lowScale = midScale;
    else
        highScale = midScale;
    end
end
fprintf('  [P-Scale Calibrated] Scale: %.4f | Achieved PSNR: %.2f dB | Target: %.2f dB (%d iters)\n', ...
    bestPScale, currentPSNR, targetPSNR_P, iter);

% ----------------------------------------------------
% 3. Calibrate B-Frame Scale for Target PSNR
% ----------------------------------------------------
sampleB = bFrameIdx(1);
pastRefIdx = bFramePastRef(1);
futureRefIdx = bFrameFutureRef(1);
[~, ~, pastSampleRecon] = image_compression_intra(frames{pastRefIdx}, bestIScale, T);
[~, ~, futureSampleRecon] = compress_p_frame(frames{futureRefIdx}, pastSampleRecon, bestPScale, T, blockSize, searchRange);

lowScale = 0.01; highScale = 100.0; bestBScale = 10.0;
iter = 0; errB = Inf;

while errB > tolPSNR && iter < maxIter
    iter = iter + 1;
    midScale = (lowScale + highScale) / 2;
    [~, currentPSNR, ~] = compress_b_frame(frames{sampleB}, pastSampleRecon, futureSampleRecon, midScale, T, blockSize, searchRange);
    
    errB = abs(currentPSNR - targetPSNR_B);
    bestBScale = midScale;
    
    if currentPSNR > targetPSNR_B
        lowScale = midScale;
    else
        highScale = midScale;
    end
end
fprintf('  [B-Scale Calibrated] Scale: %.4f | Achieved PSNR: %.2f dB | Target: %.2f dB (%d iters)\n', ...
    bestBScale, currentPSNR, targetPSNR_B, iter);
fprintf('==================================================\n\n');

%% Step 9: PASS 2 - Encoding Execution (All I -> All P -> All B)
reconstructedFrames = cell(numFrames,1);
psnrList = zeros(numFrames,1);
bitsUsedPerFrame = zeros(numFrames,1);

% Calculate average frame budget threshold across total target
avgFrameBudget = totalOriginalBits / (numFrames * 10); % Benchmark threshold reference

fprintf('--- PASS 2: Encoding Frames ---\n');

% --- STAGE A: Encode ALL I-Frames using Constant bestIScale ---
fprintf('\n[1/3] Encoding All I-Frames...\n');
activeIScale = bestIScale;
for idx = 1:numI
    i = iFrameIdx(idx);
    [compressedSize, psnrVal, reconstructedRGB] = image_compression_intra(frames{i}, activeIScale, T);
    reconstructedFrames{i} = reconstructedRGB;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = compressedSize;
    fprintf('Frame %3d/%3d [I] | Size: %7d bits | Scale: %.2f | PSNR: %.2f dB\n', ...
        i, numFrames, compressedSize, activeIScale, psnrVal);
        
    % Dynamic scale adjustment for subsequent frames
    if compressedSize > avgFrameBudget
        activeIScale = bestIScale + 0.25;
    elseif compressedSize < avgFrameBudget
        activeIScale = max(0.01, bestIScale - 0.25);
    else
        activeIScale = bestIScale;
    end
end

% --- STAGE B: Encode ALL P-Frames using Constant bestPScale ---
fprintf('\n[2/3] Encoding All P-Frames...\n');
activePScale = bestPScale;
for idx = 1:numP
    i = pFrameIdx(idx);
    refIdxPos = find(refFrameIdx == i);
    prevRecon = reconstructedFrames{refFrameIdx(refIdxPos - 1)};
    [compressedSize, psnrVal, reconstructedRGB] = compress_p_frame(frames{i}, prevRecon, activePScale, T, blockSize, searchRange);
    reconstructedFrames{i} = reconstructedRGB;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = compressedSize;
    fprintf('Frame %3d/%3d [P] | Size: %7d bits | Scale: %.2f | PSNR: %.2f dB\n', ...
        i, numFrames, compressedSize, activePScale, psnrVal);
        
    % Dynamic scale adjustment for subsequent frames
    if compressedSize > avgFrameBudget
        activePScale = bestPScale + 0.25;
    elseif compressedSize < avgFrameBudget
        activePScale = max(0.01, bestPScale - 0.25);
    else
        activePScale = bestPScale;
    end
end

% --- STAGE C: Encode ALL B-Frames using Constant bestBScale ---
fprintf('\n[3/3] Encoding All B-Frames...\n');
activeBScale = bestBScale;
for k = 1:numB
    i = bFrameIdx(k);
    pastRecon = reconstructedFrames{bFramePastRef(k)};
    futureRecon = reconstructedFrames{bFrameFutureRef(k)};
    [compressedSize, psnrVal, reconstructedRGB] = compress_b_frame(frames{i}, pastRecon, futureRecon, activeBScale, T, blockSize, searchRange);
    reconstructedFrames{i} = reconstructedRGB;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = compressedSize;
    fprintf('Frame %3d/%3d [B] | Size: %7d bits | Scale: %.2f | PSNR: %.2f dB\n', ...
        i, numFrames, compressedSize, activeBScale, psnrVal);
        
    % Dynamic scale adjustment for subsequent frames
    if compressedSize > avgFrameBudget
        activeBScale = bestBScale + 0.25;
    elseif compressedSize < avgFrameBudget
        activeBScale = max(0.01, bestBScale - 0.25);
    else
        activeBScale = bestBScale;
    end
end

%% Step 10: Decode/Reorder Sequentially & Save Video File
time = toc / 60;
totalCompressedBits = sum(bitsUsedPerFrame);
compressionRatio = totalOriginalBits / totalCompressedBits;
achievedBitrate = (totalCompressedBits / numFrames) * frameRate;

fprintf('\n==================================================\n');
fprintf('               COMPRESSION SUMMARY                \n');
fprintf('==================================================\n');
fprintf('Target Base PSNR  : %.2f dB\n', targetPSNR_Base);
fprintf('Achieved Avg PSNR : %.2f dB\n', mean(psnrList));
fprintf('Achieved Bitrate  : %.2f Mbps\n', achievedBitrate / 1e6);
fprintf('Compression Ratio : %.2f : 1\n', compressionRatio);
fprintf('Time Elapsed      : %.2f minutes\n', time);
fprintf('==================================================\n');

% Save reconstructed video sequentially (1 to N)
outputPath = fullfile(pathname, 'output_IPB_compressed.avi');
vidWriter = VideoWriter(outputPath);
vidWriter.FrameRate = frameRate;
open(vidWriter);
for i = 1:numFrames
    writeVideo(vidWriter, reconstructedFrames{i});
end
close(vidWriter);

fprintf('\nCompressed video saved to:\n%s\n', outputPath);
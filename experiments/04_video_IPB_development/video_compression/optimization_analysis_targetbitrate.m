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
GOP = 9;
refSpacing = 3;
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

%% Step 6: Target Bitrate Calculation & Budget Allocation
T = dctmtx(8);
blockSize = 16;
searchRange = 8;

userBitrateMbps = input('Enter desired target bitrate in Mbps: ');
userBitrate = userBitrateMbps * 1e6;
frameRate = vidReader.FrameRate;

% Frame type weighting ratios (I : P : B = 1.8 : 1.0 : 0.5)
weightI = 1.8;
weightP = 1.0;
weightB = 0.5;

% Apply a 97% safety coefficient so frame variance never breaches total bandwidth limit
safetyMargin = 0.97;
totalTargetBits = ((userBitrate / frameRate) * numFrames) * safetyMargin;
totalWeightPool = (numI * weightI) + (numP * weightP) + (numB * weightB);

% Bit allocation pool per frame type
totalTargetBitsI = totalTargetBits * ((numI * weightI) / totalWeightPool);
totalTargetBitsP = totalTargetBits * ((numP * weightP) / totalWeightPool);
totalTargetBitsB = totalTargetBits * ((numB * weightB) / totalWeightPool);

% Average target bits per individual frame type
targetBitsPerI = totalTargetBitsI / max(1, numI);
targetBitsPerP = totalTargetBitsP / max(1, numP);
targetBitsPerB = totalTargetBitsB / max(1, numB);

% Compute raw uncompressed metrics
originalBitsPerFrame = numel(frames{1}) * 8;
totalOriginalBits = originalBitsPerFrame * numFrames;

%% Step 7: Print Video Structure & Bit Budget Summary
fprintf('\n==================================================\n');
fprintf('               VIDEO STRUCTURE SUMMARY            \n');
fprintf('==================================================\n');
fprintf('Total Frames Read       : %d\n', numFrames);
fprintf('Uncompressed Frame Size : %d bits (%.2f KB)\n', originalBitsPerFrame, originalBitsPerFrame / 8192);
fprintf('Total Uncompressed Size : %.2f MB\n', totalOriginalBits / (8 * 1024 * 1024));
fprintf('--------------------------------------------------\n');
fprintf('Frame Counts            : I = %d | P = %d | B = %d\n', numI, numP, numB);
fprintf('Target Bitrate (User)   : %.2f Mbps\n', userBitrate / 1e6);
fprintf('Effective Budget Pool   : %.0f bits (Fixed Bandwidth Safe)\n', totalTargetBits);
fprintf('  -> I-Frames Target/Frame: %.0f bits\n', targetBitsPerI);
fprintf('  -> P-Frames Target/Frame: %.0f bits\n', targetBitsPerP);
fprintf('  -> B-Frames Target/Frame: %.0f bits\n', targetBitsPerB);
fprintf('==================================================\n\n');

%% Step 8: PASS 1 - Analytical R-Q Optimization (Fast Closed-Form Calibration)
fprintf('--- PASS 1: Analytical R-Q Quantization Optimization ---\n');

% ----------------------------------------------------
% 1. Optimize I-Frame Quantization Scale
% ----------------------------------------------------
sampleI = iFrameIdx(1);
encodeFcn_I = @(s) encodeSizeIntra(frames{sampleI}, s, T);

[bestIScale, szI] = optimize_qp_analytical(encodeFcn_I, targetBitsPerI);
errI = (szI - targetBitsPerI) / targetBitsPerI;
fprintf('  [I-Scale Optimized] Scale: %.4f | Est Output: %d bits | Target: %.0f bits | Diff: %.2f%%\n', ...
    bestIScale, szI, targetBitsPerI, errI*100);

% ----------------------------------------------------
% 2. Optimize P-Frame Quantization Scale (Mid-Sequence Reference)
% ----------------------------------------------------
midP_idx = pFrameIdx(max(1, round(numP / 2)));
refIdxPos = find(refFrameIdx == midP_idx);
prevRefIdx = refFrameIdx(refIdxPos - 1);

[~, ~, prevRefRecon] = image_compression_intra(frames{prevRefIdx}, bestIScale, T);
encodeFcn_P = @(s) encodeSizeP(frames{midP_idx}, prevRefRecon, s, T, blockSize, searchRange);

[bestPScale, szP] = optimize_qp_analytical(encodeFcn_P, targetBitsPerP);
errP = (szP - targetBitsPerP) / targetBitsPerP;
fprintf('  [P-Scale Optimized] Scale: %.4f | Est Output: %d bits | Target: %.0f bits | Diff: %.2f%%\n', ...
    bestPScale, szP, targetBitsPerP, errP*100);

% ----------------------------------------------------
% 3. Optimize B-Frame Quantization Scale (Mid-Sequence References)
% ----------------------------------------------------
midB_pos = max(1, round(numB / 2));
sampleB = bFrameIdx(midB_pos);
pastRefIdx = bFramePastRef(midB_pos);
futureRefIdx = bFrameFutureRef(midB_pos);

[~, ~, pastSampleRecon] = image_compression_intra(frames{pastRefIdx}, bestIScale, T);
[~, ~, futureSampleRecon] = compress_p_frame(frames{futureRefIdx}, pastSampleRecon, bestPScale, T, blockSize, searchRange);

encodeFcn_B = @(s) encodeSizeB(frames{sampleB}, pastSampleRecon, futureSampleRecon, s, T, blockSize, searchRange);

[bestBScale, szB] = optimize_qp_analytical(encodeFcn_B, targetBitsPerB);
errB = (szB - targetBitsPerB) / targetBitsPerB;
fprintf('  [B-Scale Optimized] Scale: %.4f | Est Output: %d bits | Target: %.0f bits | Diff: %.2f%%\n', ...
    bestBScale, szB, targetBitsPerB, errB*100);

fprintf('==================================================\n\n');

%% Step 9: PASS 2 - Encoding Execution using Analytical Quantization Scales
reconstructedFrames = cell(numFrames,1);
psnrList = zeros(numFrames,1);
bitsUsedPerFrame = zeros(numFrames,1);

fprintf('--- PASS 2: Encoding Execution ---\n');

% --- STAGE A: Encode ALL I-Frames ---
fprintf('\n[1/3] Encoding All I-Frames...\n');
for idx = 1:numI
    i = iFrameIdx(idx);
    [compressedSize, psnrVal, reconstructedRGB] = image_compression_intra(frames{i}, bestIScale, T);
    reconstructedFrames{i} = reconstructedRGB;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = compressedSize;
    fprintf('Frame %3d/%3d [I] | Size: %7d bits | Target: %7.0f bits | PSNR: %.2f dB\n', ...
        i, numFrames, compressedSize, targetBitsPerI, psnrVal);
end

% --- STAGE B: Encode ALL P-Frames ---
fprintf('\n[2/3] Encoding All P-Frames...\n');
for idx = 1:numP
    i = pFrameIdx(idx);
    refIdxPos = find(refFrameIdx == i);
    prevRecon = reconstructedFrames{refFrameIdx(refIdxPos - 1)};
    [compressedSize, psnrVal, reconstructedRGB] = compress_p_frame(frames{i}, prevRecon, bestPScale, T, blockSize, searchRange);
    reconstructedFrames{i} = reconstructedRGB;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = compressedSize;
    fprintf('Frame %3d/%3d [P] | Size: %7d bits | Target: %7.0f bits | PSNR: %.2f dB\n', ...
        i, numFrames, compressedSize, targetBitsPerP, psnrVal);
end

% --- STAGE C: Encode ALL B-Frames ---bestQP
fprintf('\n[3/3] Encoding All B-Frames...\n');
for k = 1:numB
    i = bFrameIdx(k);
    pastRecon = reconstructedFrames{bFramePastRef(k)};
    futureRecon = reconstructedFrames{bFrameFutureRef(k)};
    [compressedSize, psnrVal, reconstructedRGB] = compress_b_frame(frames{i}, pastRecon, futureRecon, bestBScale, T, blockSize, searchRange);
    reconstructedFrames{i} = reconstructedRGB;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = compressedSize;
    fprintf('Frame %3d/%3d [B] | Size: %7d bits | Target: %7.0f bits | PSNR: %.2f dB\n', ...
        i, numFrames, compressedSize, targetBitsPerB, psnrVal);
end

%% Step 10: Decode/Reorder Sequentially & Save Video File
time = toc / 60;
totalCompressedBits = sum(bitsUsedPerFrame);
compressionRatio = totalOriginalBits / totalCompressedBits;
achievedBitrate = (totalCompressedBits / numFrames) * frameRate;

fprintf('\n==================================================\n');
fprintf('               COMPRESSION SUMMARY                \n');
fprintf('==================================================\n');
fprintf('Target Bitrate (User) : %.2f Mbps\n', userBitrate / 1e6);
fprintf('Achieved Bitrate       : %.2f Mbps\n', achievedBitrate / 1e6);
fprintf('Budget Adherence       : %.2f%% of target limit\n', (achievedBitrate / userBitrate) * 100);
fprintf('Compression Ratio      : %.2f : 1\n', compressionRatio);
fprintf('Average PSNR           : %.2f dB\n', mean(psnrList));
fprintf('Time Elapsed           : %.2f minutes\n', time);
fprintf('==================================================\n');

% Reorder and write reconstructed frames sequentially
outputPath = fullfile(pathname, 'output_IPB_compressed.avi');
vidWriter = VideoWriter(outputPath);
vidWriter.FrameRate = vidReader.FrameRate;
open(vidWriter);
for i = 1:numFrames
    writeVideo(vidWriter, reconstructedFrames{i});
end
close(vidWriter);
fprintf('\nCompressed video saved to:\n%s\n', outputPath);


%% ================= LOCAL FUNCTIONS =================

function [bestScale, finalBits] = optimize_qp_analytical(encodeFcn, targetBits)

    maxIter = 5;
    tolerance = 0.05;   % 5% bitrate error allowed

    % Initial scales
    Q_low = 0.5;
    Q_high = 6.0;

    R_low = encodeFcn(Q_low);
    R_high = encodeFcn(Q_high);


    % Initial power model
    b = -(log(double(R_high))-log(double(R_low))) / ...
        (log(Q_high)-log(Q_low));

    a = exp(log(double(R_low)) + b*log(Q_low));


    % Initial estimation
    Q = (targetBits/a)^(-1/b);


    % Limit scale
    Q = max(0.001,min(30,Q));


    for iter = 1:maxIter

        currentBits = encodeFcn(Q);

        error = (currentBits-targetBits)/targetBits;


        fprintf("Iteration %d : Scale %.4f Bits %.0f Error %.2f%%\n",...
            iter,Q,currentBits,error*100);


        % convergence condition
        if abs(error)<tolerance
            break;
        end


        % Update scale
        %
        % Bits decrease when scale increases
        %
        correction = (currentBits/targetBits)^0.7;

        Q = Q * correction;


        % keep range
        Q = max(0.001,min(30,Q));

    end


    bestScale = Q;
    finalBits = currentBits;

end

function sz = encodeSizeIntra(frame, scale, T)
    [sz, ~, ~] = image_compression_intra(frame, scale, T);
end

function sz = encodeSizeP(frame, refFrame, scale, T, blockSize, searchRange)
    [sz, ~, ~] = compress_p_frame(frame, refFrame, scale, T, blockSize, searchRange);
end

function sz = encodeSizeB(frame, pastRef, futRef, scale, T, blockSize, searchRange)
    [sz, ~, ~] = compress_b_frame(frame, pastRef, futRef, scale, T, blockSize, searchRange);
end
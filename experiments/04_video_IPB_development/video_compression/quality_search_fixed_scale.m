clear; clc; close all;
addpath('I:\EEE\SEM_6\Vide_codec_Project\Image_huffman_for_full_image_try'); % Custom codec path

%% Step 1: Select Video File
[filename, pathname] = uigetfile({'*.mp4;*.avi;*.mov', 'Video Files'}, 'Select a video');
if isequal(filename,0), error('No file selected.'); end
vidReader = VideoReader(fullfile(pathname, filename));
tic;
frames = {}; frameIndex = 1;
while hasFrame(vidReader)
    frames{frameIndex} = readFrame(vidReader);
    frameIndex = frameIndex + 1;
end
numFrames = frameIndex - 1;
fprintf('Total frames read: %d\n', numFrames);

%% Step 2: Encoder & GOP Configuration
GOP = 9; refSpacing = 3; T = dctmtx(8);
blockSize = 16; searchRange = 8;
targetPSNR = input('Enter target PSNR quality in dB (e.g., 30): ');
% Safety Offset: Aim 0.3 dB below target so average sits slightly below/close to 30 dB
safeTargetI = targetPSNR + 0.4;
safeTargetP = targetPSNR;
safeTargetB = targetPSNR - 0.6;

%% Step 3: Frame Classification & Reference Mapping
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

% Collect initial reference indices
refFrameIdx = [];
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'I') || strcmp(frameTypes{i}, 'P')
        refFrameIdx(end+1) = i;
    end
end

% Reclassify trailing edge B-frames that lack future references to P-frames
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'B')
        futureCandidates = refFrameIdx(refFrameIdx > i);
        if isempty(futureCandidates)
            frameTypes{i} = 'P';
        end
    end
end

% Build finalized stage index lists
refFrameIdx = []; bFrameIdx = []; iFrameIdx = []; pFrameIdx = [];
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'I')
        iFrameIdx(end+1) = i; refFrameIdx(end+1) = i;
    elseif strcmp(frameTypes{i}, 'P')
        pFrameIdx(end+1) = i; refFrameIdx(end+1) = i;
    else
        bFrameIdx(end+1) = i;
    end
end

numI = length(iFrameIdx); numP = length(pFrameIdx); numB = length(bFrameIdx);

% Map Past and Future Reference Indices for B-Frames
bFramePastRef = zeros(numB, 1);
bFrameFutureRef = zeros(numB, 1);
for k = 1:numB
    bIdx = bFrameIdx(k);
    pastCandidates = refFrameIdx(refFrameIdx < bIdx);
    bFramePastRef(k) = pastCandidates(end);
    futureCandidates = refFrameIdx(refFrameIdx > bIdx);
    bFrameFutureRef(k) = futureCandidates(1);
end

%% Step 4: PASS 1 - Separate Analytical Calibration for I, P, and B Frames
fprintf('\n--- PASS 1: Analyzing Quality-Scale Model for I, P, B Frames ---\n');
S1 = 0.5; S2 = 4.0;

% 1. Calibrate I-Frame Scale
sampleI = frames{iFrameIdx(1)};
[~, psnrI1, ~] = image_compression_intra(sampleI, S1, T);
[~, psnrI2, ~] = image_compression_intra(sampleI, S2, T);
alphaI = -(psnrI2 - psnrI1) / (log(S2) - log(S1));
betaI  = psnrI1 + alphaI * log(S1);
bestIScale = exp((betaI-safeTargetI)/alphaI);
bestIScale = max(0.01, min(30.0, bestIScale));

% 2. Calibrate P-Frame Scale
sampleP_idx = pFrameIdx(1);
[~, ~, refReconI] = image_compression_intra(frames{iFrameIdx(1)}, bestIScale, T);
[~, psnrP1, ~] = compress_p_frame(frames{sampleP_idx}, refReconI, S1, T, blockSize, searchRange);
[~, psnrP2, ~] = compress_p_frame(frames{sampleP_idx}, refReconI, S2, T, blockSize, searchRange);
alphaP = -(psnrP2 - psnrP1) / (log(S2) - log(S1));
betaP  = psnrP1 + alphaP * log(S1);
bestPScale = exp((betaP-safeTargetP)/alphaP);
bestPScale = max(0.01, min(30.0, bestPScale));

% 3. Calibrate B-Frame Scale
sampleB_idx = bFrameIdx(1);
pastRefSample = bFramePastRef(1);
futureRefSample = bFrameFutureRef(1);

[~, ~, pastSampleRecon] = image_compression_intra(frames{pastRefSample}, bestIScale, T);
[~, ~, futureSampleRecon] = compress_p_frame(frames{futureRefSample}, pastSampleRecon, bestPScale, T, blockSize, searchRange);

[~, psnrB1, ~] = compress_b_frame(frames{sampleB_idx}, pastSampleRecon, futureSampleRecon, S1, T, blockSize, searchRange);
[~, psnrB2, ~] = compress_b_frame(frames{sampleB_idx}, pastSampleRecon, futureSampleRecon, S2, T, blockSize, searchRange);
alphaB = -(psnrB2 - psnrB1) / (log(S2) - log(S1));
betaB  = psnrB1 + alphaB * log(S1);
bestBScale = exp((betaB-safeTargetB)/alphaB);
bestBScale = max(0.01, min(30.0, bestBScale));

%fprintf('  [Calibrated Scales for ~%.1f dB Target]\n', safeTargetPSNR);
fprintf('  -> Optimal I-Scale : %.4f\n', bestIScale);
fprintf('  -> Optimal P-Scale : %.4f\n', bestPScale);
fprintf('  -> Optimal B-Scale : %.4f\n', bestBScale);

%% Step 5: PASS 2 - Video Encoding Execution (All I -> All P -> All B)
reconstructedFrames = cell(numFrames,1);
psnrList = zeros(numFrames,1);
bitsUsedPerFrame = zeros(numFrames,1);

fprintf('\n--- PASS 2: Encoding Execution (All I -> All P -> All B) ---\n');

% ----------------------------------------------------
% STAGE 1: Encode ALL I-Frames
% ----------------------------------------------------
fprintf('\n[1/3] Encoding All I-Frames...\n');
for idx = 1:numI
    i = iFrameIdx(idx);
    [bits, psnrVal, reconImg] = image_compression_intra(frames{i}, bestIScale, T);
    
    reconstructedFrames{i} = reconImg;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = bits;
    
    fprintf('Frame %3d/%3d [I] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB\n', ...
        i, numFrames, bits, psnrVal, targetPSNR);
end

% ----------------------------------------------------
% STAGE 2: Encode ALL P-Frames
% ----------------------------------------------------
fprintf('\n[2/3] Encoding All P-Frames...\n');
for idx = 1:numP
    i = pFrameIdx(idx);
    
    refPos = find(refFrameIdx == i);
    prevRefIdx = refFrameIdx(refPos - 1);
    prevRecon = reconstructedFrames{prevRefIdx};
    
    [bits, psnrVal, reconImg] = compress_p_frame(frames{i}, prevRecon, bestPScale, T, blockSize, searchRange);
    
    reconstructedFrames{i} = reconImg;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = bits;
    
    fprintf('Frame %3d/%3d [P] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB\n', ...
        i, numFrames, bits, psnrVal, targetPSNR);
end

% ----------------------------------------------------
% STAGE 3: Encode ALL B-Frames (Past + Future References)
% ----------------------------------------------------
fprintf('\n[3/3] Encoding All B-Frames (Past + Future References)...\n');
for k = 1:numB
    i = bFrameIdx(k);
    
    pastRecon = reconstructedFrames{bFramePastRef(k)};
    futureRecon = reconstructedFrames{bFrameFutureRef(k)};
    
    [bits, psnrVal, reconImg] = compress_b_frame(frames{i}, pastRecon, futureRecon, bestBScale, T, blockSize, searchRange);
    
    reconstructedFrames{i} = reconImg;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = bits;
    
    fprintf('Frame %3d/%3d [B] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB\n', ...
        i, numFrames, bits, psnrVal, targetPSNR);
end

%% Step 6: Save Compressed Output Video File in Display Order (1 to N)
outputVideoPath = fullfile(pathname, 'compressed_quality_output.avi');
vidWriter = VideoWriter(outputVideoPath, 'Uncompressed AVI');
vidWriter.FrameRate = vidReader.FrameRate;
open(vidWriter);
for i = 1:numFrames
    writeVideo(vidWriter, reconstructedFrames{i});
end
close(vidWriter);

%% Step 7: Final Summary
timeElapsed = toc / 60;
totalBits = sum(bitsUsedPerFrame);
achievedBitrate = (totalBits / numFrames) * vidReader.FrameRate;
avgPSNR = mean(psnrList);
fprintf('\n==========================================================\n');
fprintf('                 FINAL PERFORMANCE SUMMARY                \n');
fprintf('==========================================================\n');
fprintf('Requested Target PSNR    : %.2f dB\n', targetPSNR);
fprintf('Achieved Average PSNR    : %.2f dB\n', avgPSNR);
fprintf('Difference from Target   : %.2f dB\n', avgPSNR - targetPSNR);
fprintf('Resulting Bitrate        : %.2f Mbps\n', achievedBitrate / 1e6);
fprintf('Time Elapsed             : %.2f minutes\n', timeElapsed);
fprintf('Saved Compressed Video   : %s\n', outputVideoPath);
fprintf('==========================================================\n');
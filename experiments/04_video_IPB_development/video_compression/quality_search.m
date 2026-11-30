clear; clc; close all;
addpath('I:\EEE\SEM_6\Vide_codec_Project\Image_huffman_for_full_image_try'); % Custom codec path

%% Step 1: Select Video File
[filename, pathname] = uigetfile({'*.mp4;*.avi;*.mov', 'Video Files'}, 'Select a video');
if isequal(filename,0)
    error('No file selected.');
end
fullVideoPath = fullfile(pathname, filename);

%% Step 2: Read Video Frames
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

%% Step 3: Encoder & GOP Configuration
GOP = 9;
refSpacing = 3;
T = dctmtx(8);
blockSize = 16;
searchRange = 8;

% User input for Target Quality (PSNR in dB)
targetPSNR = input('Enter target PSNR quality in dB (e.g., 32, 35, 38): ');

%% Step 4: Frame Classification & Trailing Fix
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

% Collect Reference Frame Indices first
refFrameIdx = [];
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'I') || strcmp(frameTypes{i}, 'P')
        refFrameIdx(end+1) = i;
    end
end

% Reclassify trailing edge B-frames lacking future reference
for i = 1:numFrames
    if strcmp(frameTypes{i}, 'B')
        futureCandidates = refFrameIdx(refFrameIdx > i);
        if isempty(futureCandidates)
            frameTypes{i} = 'P';
        end
    end
end

% Finalize Stage Lists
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

%% Step 5: Quality Feedback Controller Setup
scale = 1.0;            % Initial Quantization Scale

% Adaptive controller parameters
kpSmall = 0.03;         % Fine adjustment
kpMedium = 0.08;        % Medium adjustment
kpLarge = 0.18;         % Fast convergence

tolerance = 0.30;       % PSNR tolerance (dB)

minScale = 0.01;
maxScale = 30.0;

reconstructedFrames = cell(numFrames,1);
psnrList = zeros(numFrames,1);
bitsUsedPerFrame = zeros(numFrames,1);

%{
fprintf('\n==========================================================\n');
fprintf('   QUALITY-DRIVEN ENCODING (ALL I -> ALL P -> ALL B)       \n');
fprintf('==========================================================\n');
fprintf('Target Quality (PSNR) : %.2f dB\n', targetPSNR);
fprintf('Feedback Gain (Kp)    : %.3f\n', kp);
fprintf('Frame Counts          : I = %d | P = %d | B = %d\n', numI, numP, numB);
fprintf('==========================================================\n\n');
%}

%% Step 6: Stage 1 - Encode ALL I-Frames
fprintf('--- STAGE 1: Encoding All I-Frames ---\n');
for idx = 1:numI
    i = iFrameIdx(idx);
    
    [bits, psnrVal, reconImg] = image_compression_intra(frames{i}, scale, T);
    
    reconstructedFrames{i} = reconImg;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = bits;
    
    % Feedback Adjustment
    qualityError = targetPSNR - psnrVal;
    oldScale = scale;

    %----------------------------------------------------------
    % Adaptive convergence controller
    %----------------------------------------------------------

    absErr = abs(qualityError);

    % Already close enough
    if absErr <= tolerance

        scale = scale;

    else

        % Select gain automatically
        if absErr > 5
            gain = kpLarge;
        elseif absErr > 2
            gain = kpMedium;
        else
            gain = kpSmall;
        end

        % Update scale
        scale = scale - gain * qualityError;

    end

    % Keep scale within limits
    scale = max(minScale, min(maxScale, scale));
    
    fprintf('Frame %3d/%3d [I] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
        i, numFrames, bits, psnrVal, targetPSNR, oldScale, scale);
end

%% Step 7: Stage 2 - Encode ALL P-Frames
fprintf('\n--- STAGE 2: Encoding All P-Frames ---\n');
for idx = 1:numP
    i = pFrameIdx(idx);
    
    posInGOP = mod(i-1, GOP);
    refPos = find(refFrameIdx == i);
    prevRefIdx = refFrameIdx(refPos - 1);
    prevRecon = reconstructedFrames{prevRefIdx};
    
    [bits, psnrVal, reconImg] = compress_p_frame(frames{i}, prevRecon, scale, T, blockSize, searchRange);
    
    reconstructedFrames{i} = reconImg;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = bits;
    
    % Feedback Adjustment
    qualityError = targetPSNR - psnrVal;
    oldScale = scale;

    %----------------------------------------------------------
    % Adaptive convergence controller
    %----------------------------------------------------------

    absErr = abs(qualityError);

    % Already close enough
    if absErr <= tolerance

        scale = scale;

    else

        % Select gain automatically
        if absErr > 5
            gain = kpLarge;
        elseif absErr > 2
            gain = kpMedium;
        else
            gain = kpSmall;
        end

        % Update scale
        scale = scale - gain * qualityError;

    end

    % Keep scale within limits
    scale = max(minScale, min(maxScale, scale));
    
    fprintf('Frame %3d/%3d [P] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
        i, numFrames, bits, psnrVal, targetPSNR, oldScale, scale);
end

%% Step 8: Stage 3 - Encode ALL B-Frames (With True Future Reference!)
fprintf('\n--- STAGE 3: Encoding All B-Frames (Past + Future References) ---\n');
for k = 1:numB
    i = bFrameIdx(k);
    
    pastRecon = reconstructedFrames{bFramePastRef(k)};
    futureRecon = reconstructedFrames{bFrameFutureRef(k)}; % Guaranteed to exist now!
    
    [bits, psnrVal, reconImg] = compress_b_frame(frames{i}, pastRecon, futureRecon, scale, T, blockSize, searchRange);
    
    reconstructedFrames{i} = reconImg;
    psnrList(i) = psnrVal;
    bitsUsedPerFrame(i) = bits;
    
    % Feedback Adjustment
    qualityError = targetPSNR - psnrVal;
    oldScale = scale;

    %----------------------------------------------------------
    % Adaptive convergence controller
    %----------------------------------------------------------

    absErr = abs(qualityError);

    % Already close enough
    if absErr <= tolerance

        scale = scale;

    else

        % Select gain automatically
        if absErr > 5
            gain = kpLarge;
        elseif absErr > 2
            gain = kpMedium;
        else
            gain = kpSmall;
        end

        % Update scale
        scale = scale - gain * qualityError;

    end

    % Keep scale within limits
    scale = max(minScale, min(maxScale, scale));
    
    fprintf('Frame %3d/%3d [B] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
        i, numFrames, bits, psnrVal, targetPSNR, oldScale, scale);
end

%% Step 9: Save Compressed Output Video File in Correct Display Sequence (1 to N)
outputVideoPath = fullfile(pathname, 'compressed_quality_output.avi');
vidWriter = VideoWriter(outputVideoPath, 'Uncompressed AVI');
vidWriter.FrameRate = vidReader.FrameRate;
open(vidWriter);
for i = 1:numFrames
    writeVideo(vidWriter, reconstructedFrames{i});
end
close(vidWriter);

%% Step 10: Summary Performance
timeElapsed = toc / 60;
totalBits = sum(bitsUsedPerFrame);
achievedBitrate = (totalBits / numFrames) * vidReader.FrameRate;
avgPSNR = mean(psnrList);
totalOriginalBits = numel(frames{1}) * 8 * numFrames;
compressionRatio = totalOriginalBits / totalBits;

fprintf('\n==========================================================\n');
fprintf('                 FINAL PERFORMANCE SUMMARY                \n');
fprintf('==========================================================\n');
fprintf('Target PSNR Quality      : %.2f dB\n', targetPSNR);
fprintf('Achieved Average PSNR    : %.2f dB (Error: %.2f dB)\n', avgPSNR, avgPSNR - targetPSNR);
fprintf('Resulting Bitrate        : %.2f Mbps\n', achievedBitrate / 1e6);
fprintf('Compression Ratio        : %.2f : 1\n', compressionRatio);
fprintf('Time Elapsed             : %.2f minutes\n', timeElapsed);
fprintf('==========================================================\n');
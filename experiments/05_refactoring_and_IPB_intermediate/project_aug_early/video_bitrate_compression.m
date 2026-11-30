function video_bitrate_compression(fullVideoPath, userBitrateMbps, filename, pathname)
    % Add custom codec path
    if nargin >= 3 && ~isempty(pathname)
        addpath(pathname);
    end

    %% Step 1: Read Video Frames
    vidReader = VideoReader(fullVideoPath);
    tic;
    frames = {}; frameIndex = 1;
    while hasFrame(vidReader)
        frames{frameIndex} = readFrame(vidReader);
        frameIndex = frameIndex + 1;
    end
    numFrames = frameIndex - 1;
    frameRate = vidReader.FrameRate;
    fprintf('Total frames read: %d | Frame Rate: %.2f fps\n', numFrames, frameRate);

    %% Step 2: GOP Configuration & Frame Classification
    GOP = 9; refSpacing = 3;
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

    % Trailing B-frame fix
    refFrameIdx = [];
    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'I') || strcmp(frameTypes{i}, 'P')
            refFrameIdx(end+1) = i;
        end
    end
    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'B')
            futureCandidates = refFrameIdx(refFrameIdx > i);
            if isempty(futureCandidates), frameTypes{i} = 'P'; end
        end
    end

    % Categorize Stage Indices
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

    % B-Frame Reference Mapping
    bFramePastRef = zeros(numB, 1); bFrameFutureRef = zeros(numB, 1);
    for k = 1:numB
        bIdx = bFrameIdx(k);
        pastCandidates = refFrameIdx(refFrameIdx < bIdx);
        bFramePastRef(k) = pastCandidates(end);
        futureCandidates = refFrameIdx(refFrameIdx > bIdx);
        bFrameFutureRef(k) = futureCandidates(1);
    end

    %% Step 3: Budget Allocation
    T = dctmtx(8); blockSize = 16; searchRange = 8;
    userBitrate = userBitrateMbps * 1e6;
    weightI = 1.8; weightP = 1.0; weightB = 0.5;
    totalTargetBits = (userBitrate / frameRate) * numFrames;
    totalWeightPool = (numI * weightI) + (numP * weightP) + (numB * weightB);

    totalTargetBitsI = totalTargetBits * ((numI * weightI) / totalWeightPool);
    totalTargetBitsP = totalTargetBits * ((numP * weightP) / totalWeightPool);
    totalTargetBitsB = totalTargetBits * ((numB * weightB) / totalWeightPool);

    targetBitsI = totalTargetBitsI / max(1, numI);
    targetBitsP = totalTargetBitsP / max(1, numP);
    targetBitsB = totalTargetBitsB / max(1, numB);

    %% Step 4: Pre-Calibration via Log-Linear Interpolation
    fprintf('\n--- Calibrating Initial Scales (Log-Linear Method) ---\n');
    sampleI = iFrameIdx(1);
    initScaleI = calibrate_scale_bitrate_loglinear(@(s) image_compression_intra(frames{sampleI}, s, T), targetBitsI);
    [~, ~, sampleI_Recon] = image_compression_intra(frames{sampleI}, initScaleI, T);

    if numP > 0
        sampleP = pFrameIdx(max(1, round(numP / 2)));
        refPos = find(refFrameIdx == sampleP);
        prevRef = refFrameIdx(refPos - 1);
        if prevRef == sampleI, prevReconP = sampleI_Recon;
        else, [~, ~, prevReconP] = image_compression_intra(frames{prevRef}, initScaleI, T); end
        initScaleP = calibrate_scale_bitrate_loglinear(@(s) compress_p_frame(frames{sampleP}, prevReconP, s, T, blockSize, searchRange), targetBitsP);
    else
        initScaleP = initScaleI;
    end

    if numB > 0
        sampleB = bFrameIdx(max(1, round(numB / 2)));
        pastRef = bFramePastRef(max(1, round(numB / 2)));
        futRef = bFrameFutureRef(max(1, round(numB / 2)));
        if pastRef == sampleI, pastReconB = sampleI_Recon;
        else, [~, ~, pastReconB] = image_compression_intra(frames{pastRef}, initScaleI, T); end
        [~, ~, futReconB] = compress_p_frame(frames{futRef}, pastReconB, initScaleP, T, blockSize, searchRange);
        initScaleB = calibrate_scale_bitrate_loglinear(@(s) compress_b_frame(frames{sampleB}, pastReconB, futReconB, s, T, blockSize, searchRange), targetBitsB);
    else
        initScaleB = initScaleP;
    end

    fprintf('Initial Scales -> I: %.3f | P: %.3f | B: %.3f\n', initScaleI, initScaleP, initScaleB);

    %% Step 5: Frame-by-Frame Encoding
    reconstructedFrames = cell(numFrames,1);
    psnrList = zeros(numFrames,1);
    bitsUsedPerFrame = zeros(numFrames,1);
    kpSmall = 0.03; kpMedium = 0.08; kpLarge = 0.18;

    % STAGE 1: I-Frames
    fprintf('\n--- Encoding Stage 1: All I-Frames ---\n');
    remainingBitsI = totalTargetBitsI; scale = initScaleI;
    for idx = 1:numI
        i = iFrameIdx(idx);
        targetThisFrame = remainingBitsI / (numI - idx + 1);
        oldScale = scale;

        [compressedSize, psnrVal, reconstructedRGB] = image_compression_intra(frames{i}, scale, T);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal;
        bitsUsedPerFrame(i) = compressedSize; remainingBitsI = remainingBitsI - compressedSize;

        % Error-based predictive update
        bitErrRel = (compressedSize - targetThisFrame) / targetThisFrame;
        absErr = abs(bitErrRel);
        if absErr > 0.05
            gain = (absErr > 0.30)*kpLarge + (absErr <= 0.30 && absErr > 0.10)*kpMedium + (absErr <= 0.10)*kpSmall;
            scale = scale + gain * bitErrRel * scale;
        end
        scale = max(0.01, min(50.0, scale));

        fprintf('Frame %3d/%3d [I] | Bits: %7d | Target: %7.0f | PSNR: %5.2f dB | Scale: %.3f -> %.3f\n', ...
            i, numFrames, compressedSize, targetThisFrame, psnrVal, oldScale, scale);
    end

    % STAGE 2: P-Frames
    fprintf('\n--- Encoding Stage 2: All P-Frames ---\n');
    remainingBitsP = totalTargetBitsP; scale = initScaleP;
    for idx = 1:numP
        i = pFrameIdx(idx);
        targetThisFrame = remainingBitsP / (numP - idx + 1);
        refPos = find(refFrameIdx == i);
        prevRecon = reconstructedFrames{refFrameIdx(refPos - 1)};
        oldScale = scale;

        [compressedSize, psnrVal, reconstructedRGB] = compress_p_frame(frames{i}, prevRecon, scale, T, blockSize, searchRange);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal;
        bitsUsedPerFrame(i) = compressedSize; remainingBitsP = remainingBitsP - compressedSize;

        bitErrRel = (compressedSize - targetThisFrame) / targetThisFrame;
        absErr = abs(bitErrRel);
        if absErr > 0.05
            gain = (absErr > 0.30)*kpLarge + (absErr <= 0.30 && absErr > 0.10)*kpMedium + (absErr <= 0.10)*kpSmall;
            scale = scale + gain * bitErrRel * scale;
        end
        scale = max(0.01, min(50.0, scale));

        fprintf('Frame %3d/%3d [P] | Bits: %7d | Target: %7.0f | PSNR: %5.2f dB | Scale: %.3f -> %.3f\n', ...
            i, numFrames, compressedSize, targetThisFrame, psnrVal, oldScale, scale);
    end

    % STAGE 3: B-Frames
    fprintf('\n--- Encoding Stage 3: All B-Frames ---\n');
    remainingBitsB = totalTargetBitsB; scale = initScaleB;
    for k = 1:numB
        i = bFrameIdx(k);
        targetThisFrame = remainingBitsB / (numB - k + 1);
        pastRecon = reconstructedFrames{bFramePastRef(k)};
        futureRecon = reconstructedFrames{bFrameFutureRef(k)};
        oldScale = scale;

        [compressedSize, psnrVal, reconstructedRGB] = compress_b_frame(frames{i}, pastRecon, futureRecon, scale, T, blockSize, searchRange);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal;
        bitsUsedPerFrame(i) = compressedSize; remainingBitsB = remainingBitsB - compressedSize;

        bitErrRel = (compressedSize - targetThisFrame) / targetThisFrame;
        absErr = abs(bitErrRel);
        if absErr > 0.05
            gain = (absErr > 0.30)*kpLarge + (absErr <= 0.30 && absErr > 0.10)*kpMedium + (absErr <= 0.10)*kpSmall;
            scale = scale + gain * bitErrRel * scale;
        end
        scale = max(0.01, min(50.0, scale));

        fprintf('Frame %3d/%3d [B] | Bits: %7d | Target: %7.0f | PSNR: %5.2f dB | Scale: %.3f -> %.3f\n', ...
            i, numFrames, compressedSize, targetThisFrame, psnrVal, oldScale, scale);
    end

    %% Step 6: Export & Final Results Display
    % === ADD/UPDATE HERE: Export File with Original Name ===
    [~, baseFileName, ~] = fileparts(filename);
    outputFileName = sprintf('%s_compressed_bitrate.avi', baseFileName);
    outputPath = fullfile(pathname, outputFileName);

    vidWriter = VideoWriter(outputPath, 'Uncompressed AVI');
    vidWriter.FrameRate = frameRate; 
    open(vidWriter);
    for i = 1:numFrames 
        writeVideo(vidWriter, reconstructedFrames{i}); 
    end
    close(vidWriter);
    % =======================================================

    timeElapsed = toc / 60;
    totalBits = sum(bitsUsedPerFrame);
    achievedBitrate = (totalBits / numFrames) * frameRate;
    avgPSNR = mean(psnrList);
    totalOriginalBits = numel(frames{1}) * 8 * numFrames;
    compressionRatio = totalOriginalBits / totalBits;

    fprintf('\n==========================================================\n');
    fprintf('           BITRATE COMPRESSION PERFORMANCE SUMMARY        \n');
    fprintf('==========================================================\n');
    fprintf('Target Bitrate           : %.2f Mbps\n', userBitrateMbps);
    fprintf('Achieved Bitrate         : %.2f Mbps\n', achievedBitrate / 1e6);
    fprintf('Achieved Average PSNR    : %.2f dB\n', avgPSNR);
    fprintf('Compression Ratio        : %.2f : 1\n', compressionRatio);
    fprintf('Time Elapsed             : %.2f minutes\n', timeElapsed);
    fprintf('Output Saved To          : %s\n', outputPath);
    fprintf('==========================================================\n');
end
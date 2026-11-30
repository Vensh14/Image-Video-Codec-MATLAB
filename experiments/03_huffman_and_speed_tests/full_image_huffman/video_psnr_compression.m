function video_psnr_compression(fullVideoPath, targetPSNR, filename, pathname)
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

    %% Step 2: GOP Configuration & Classification
    GOP = 9; refSpacing = 3;
    frameTypes = cell(numFrames,1);
    for i = 1:numFrames
        posInGOP = mod(i-1, GOP);
        if posInGOP == 0, frameTypes{i} = 'I';
        elseif mod(posInGOP, refSpacing) == 0, frameTypes{i} = 'P';
        else, frameTypes{i} = 'B'; end
    end

    refFrameIdx = [];
    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'I') || strcmp(frameTypes{i}, 'P'), refFrameIdx(end+1) = i; end
    end
    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'B')
            futureCandidates = refFrameIdx(refFrameIdx > i);
            if isempty(futureCandidates), frameTypes{i} = 'P'; end
        end
    end

    refFrameIdx = []; bFrameIdx = []; iFrameIdx = []; pFrameIdx = [];
    for i = 1:numFrames
        if strcmp(frameTypes{i}, 'I'), iFrameIdx(end+1) = i; refFrameIdx(end+1) = i;
        elseif strcmp(frameTypes{i}, 'P'), pFrameIdx(end+1) = i; refFrameIdx(end+1) = i;
        else, bFrameIdx(end+1) = i; end
    end
    numI = length(iFrameIdx); numP = length(pFrameIdx); numB = length(bFrameIdx);

    bFramePastRef = zeros(numB, 1); bFrameFutureRef = zeros(numB, 1);
    for k = 1:numB
        bIdx = bFrameIdx(k);
        pastCandidates = refFrameIdx(refFrameIdx < bIdx);
        bFramePastRef(k) = pastCandidates(end);
        futureCandidates = refFrameIdx(refFrameIdx > bIdx);
        bFrameFutureRef(k) = futureCandidates(1);
    end

    %% Step 3: Pre-Calibration via Log-Linear Interpolation
    T = dctmtx(8); blockSize = 16; searchRange = 8;
    fprintf('\n--- Calibrating Initial Scales for Target PSNR (%.2f dB) ---\n', targetPSNR);

    sampleI = iFrameIdx(1);
    initScaleI = calibrate_scale_psnr_loglinear(@(s) image_compression_intra(frames{sampleI}, s, T), targetPSNR);
    [~, ~, sampleI_Recon] = image_compression_intra(frames{sampleI}, initScaleI, T);

    if numP > 0
        sampleP = pFrameIdx(max(1, round(numP / 2)));
        refPos = find(refFrameIdx == sampleP);
        prevRef = refFrameIdx(refPos - 1);
        if prevRef == sampleI, prevReconP = sampleI_Recon;
        else, [~, ~, prevReconP] = image_compression_intra(frames{prevRef}, initScaleI, T); end
        initScaleP = calibrate_scale_psnr_loglinear(@(s) compress_p_frame(frames{sampleP}, prevReconP, s, T, blockSize, searchRange), targetPSNR);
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
        initScaleB = calibrate_scale_psnr_loglinear(@(s) compress_b_frame(frames{sampleB}, pastReconB, futReconB, s, T, blockSize, searchRange), targetPSNR);
    else
        initScaleB = initScaleP;
    end

    fprintf('Initial Scales -> I: %.3f | P: %.3f | B: %.3f\n', initScaleI, initScaleP, initScaleB);

    %% Step 4: Frame-by-Frame Encoding with Adaptive Scale Adjustment
    reconstructedFrames = cell(numFrames,1);
    psnrList = zeros(numFrames,1);
    bitsUsedPerFrame = zeros(numFrames,1);
    kpSmall = 0.03; kpMedium = 0.08; kpLarge = 0.18; tolerance = 0.30;

    % STAGE 1: I-Frames
    fprintf('\n--- Encoding Stage 1: All I-Frames ---\n');
    scale = initScaleI;
    for idx = 1:numI
        i = iFrameIdx(idx); oldScale = scale;
        [compressedSize, psnrVal, reconstructedRGB] = image_compression_intra(frames{i}, scale, T);

        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal; bitsUsedPerFrame(i) = compressedSize;

        % Quality error update equation: S_{k+1} = S_k - gain * (targetPSNR - obtainedPSNR)
        qualityErr = targetPSNR - psnrVal; absErr = abs(qualityErr);
        if absErr > tolerance
            gain = (absErr > 5.0)*kpLarge + (absErr <= 5.0 && absErr > 2.0)*kpMedium + (absErr <= 2.0)*kpSmall;
            scale = scale - gain * qualityErr;
        end
        scale = max(0.01, min(50.0, scale));

        fprintf('Frame %3d/%3d [I] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
            i, numFrames, compressedSize, psnrVal, targetPSNR, oldScale, scale);
    end

    % STAGE 2: P-Frames
    fprintf('\n--- Encoding Stage 2: All P-Frames ---\n');
    scale = initScaleP;
    for idx = 1:numP
        i = pFrameIdx(idx); oldScale = scale;
        refPos = find(refFrameIdx == i);
        prevRecon = reconstructedFrames{refFrameIdx(refPos - 1)};

        [compressedSize, psnrVal, reconstructedRGB] = compress_p_frame(frames{i}, prevRecon, scale, T, blockSize, searchRange);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal; bitsUsedPerFrame(i) = compressedSize;

        qualityErr = targetPSNR - psnrVal; absErr = abs(qualityErr);
        if absErr > tolerance
            gain = (absErr > 5.0)*kpLarge + (absErr <= 5.0 && absErr > 2.0)*kpMedium + (absErr <= 2.0)*kpSmall;
            scale = scale - gain * qualityErr;
        end
        scale = max(0.01, min(50.0, scale));

        fprintf('Frame %3d/%3d [P] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
            i, numFrames, compressedSize, psnrVal, targetPSNR, oldScale, scale);
    end

    % STAGE 3: B-Frames
    fprintf('\n--- Encoding Stage 3: All B-Frames ---\n');
    scale = initScaleB;
    for k = 1:numB
        i = bFrameIdx(k); oldScale = scale;
        pastRecon = reconstructedFrames{bFramePastRef(k)};
        futureRecon = reconstructedFrames{bFrameFutureRef(k)};

        [compressedSize, psnrVal, reconstructedRGB] = compress_b_frame(frames{i}, pastRecon, futureRecon, scale, T, blockSize, searchRange);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal; bitsUsedPerFrame(i) = compressedSize;

        qualityErr = targetPSNR - psnrVal; absErr = abs(qualityErr);
        if absErr > tolerance
            gain = (absErr > 5.0)*kpLarge + (absErr <= 5.0 && absErr > 2.0)*kpMedium + (absErr <= 2.0)*kpSmall;
            scale = scale - gain * qualityErr;
        end
        scale = max(0.01, min(50.0, scale));

        fprintf('Frame %3d/%3d [B] | Bits: %7d | PSNR: %5.2f dB | Target: %.2f dB | Scale: %.3f -> %.3f\n', ...
            i, numFrames, compressedSize, psnrVal, targetPSNR, oldScale, scale);
    end

    %% Step 5: Export & Final Results Display
    % === ADD/UPDATE HERE: Export File with Original Name ===
    [~, baseFileName, ~] = fileparts(filename);
    outputFileName = sprintf('%s_compressed_psnr.avi', baseFileName);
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
    fprintf('            PSNR COMPRESSION PERFORMANCE SUMMARY          \n');
    fprintf('==========================================================\n');
    fprintf('Target PSNR Quality      : %.2f dB\n', targetPSNR);
    fprintf('Achieved Average PSNR    : %.2f dB (Error: %.2f dB)\n', avgPSNR, avgPSNR - targetPSNR);
    fprintf('Resulting Bitrate        : %.2f Mbps\n', achievedBitrate / 1e6);
    fprintf('Compression Ratio        : %.2f : 1\n', compressionRatio);
    fprintf('Time Elapsed             : %.2f minutes\n', timeElapsed);
    fprintf('Output Saved To          : %s\n', outputPath);
    fprintf('==========================================================\n');
end
function video_psnr_compression(fullVideoPath, targetPSNR, filename, pathname)
% VIDEO_PSNR_COMPRESSION  Encodes a video to hit a target PSNR quality level.
%
% REFACTOR NOTE: this function shared roughly 70% of its code verbatim
% with video_bitrate_compression.m. See the REFACTOR NOTE at the top of
% that file for the full list of shared helper functions now used by both.
% The remaining logic in this file - targeting the same PSNR value for
% every frame and the PSNR-error-driven scale control law - is what's
% actually UNIQUE to quality-targeted encoding (see update_scale_psnr_control.m,
% which used to be copy-pasted 3x below).

    if nargin >= 3 && ~isempty(pathname)
        addpath(pathname);
        % Add custom codec path
    end

    %% Step 1: Read Video Frames
    tic;
    [frames, numFrames, frameRate] = read_video_frames(fullVideoPath);
    fprintf('Total frames read: %d | Frame Rate: %.2f fps\n', numFrames, frameRate);

    %% Step 2: GOP Configuration & Classification
    GOP = 9; refSpacing = 3;
    [~, refFrameIdx, iFrameIdx, pFrameIdx, bFrameIdx, bFramePastRef, bFrameFutureRef] = ...
        classify_gop_frames(numFrames, GOP, refSpacing);

    numI = length(iFrameIdx); numP = length(pFrameIdx); numB = length(bFrameIdx);

    %% Step 3: Pre-Calibration via Log-Linear Interpolation
    T = dctmtx(8); blockSize = 16; searchRange = 8;
    fprintf('\n--- Calibrating Initial Scales for Target PSNR (%.2f dB) ---\n', targetPSNR);

    [initScaleI, initScaleP, initScaleB] = calibrate_initial_scales(frames, T, blockSize, searchRange, ...
        iFrameIdx, pFrameIdx, bFrameIdx, refFrameIdx, bFramePastRef, bFrameFutureRef, ...
        @calibrate_scale_psnr_loglinear, targetPSNR, targetPSNR, targetPSNR);
    % PSNR mode: every frame type calibrates against the SAME target PSNR,
    % using the PSNR-targeted calibration function

    fprintf('Initial Scales -> I: %.3f | P: %.3f | B: %.3f\n', initScaleI, initScaleP, initScaleB);

    %% Step 4: Frame-by-Frame Encoding with Adaptive Scale Adjustment
    reconstructedFrames = cell(numFrames,1);
    psnrList = zeros(numFrames,1);
    bitsUsedPerFrame = zeros(numFrames,1);
    kpSmall = 0.03; kpMedium = 0.1; kpLarge = 0.28; tolerance = 0.05;

    % STAGE 1: I-Frames
    fprintf('\n--- Encoding Stage 1: All I-Frames ---\n');
    scale = initScaleI;
    for idx = 1:numI
        i = iFrameIdx(idx); oldScale = scale;
        [compressedSize, psnrVal, reconstructedRGB] = intra_compression(frames{i}, scale, T);

        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal; bitsUsedPerFrame(i) = compressedSize;

        scale = update_scale_psnr_control(scale, psnrVal, targetPSNR, tolerance, kpSmall, kpMedium, kpLarge);

        print_psnr_frame_progress(i, numFrames, 'I', compressedSize, psnrVal, targetPSNR, oldScale, scale);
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

        scale = update_scale_psnr_control(scale, psnrVal, targetPSNR, tolerance, kpSmall, kpMedium, kpLarge);

        print_psnr_frame_progress(i, numFrames, 'P', compressedSize, psnrVal, targetPSNR, oldScale, scale);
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

        scale = update_scale_psnr_control(scale, psnrVal, targetPSNR, tolerance, kpSmall, kpMedium, kpLarge);

        print_psnr_frame_progress(i, numFrames, 'B', compressedSize, psnrVal, targetPSNR, oldScale, scale);
    end

    %% Step 5: Export & Final Results Display
    outputPath = write_compressed_video(reconstructedFrames, numFrames, frameRate, filename, pathname, 'compressed_psnr');

    timeElapsed = toc / 60;
    [totalBits, achievedBitrate, avgPSNR, compressionRatio] = compute_summary_stats(bitsUsedPerFrame, psnrList, numFrames, frameRate, frames);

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

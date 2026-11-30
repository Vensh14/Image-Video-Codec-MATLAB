function video_bitrate_compression(fullVideoPath, userBitrateMbps, filename, pathname)
% VIDEO_BITRATE_COMPRESSION  Encodes a video to hit a target average bitrate.
%
% REFACTOR NOTE: this function shared roughly 70% of its code verbatim
% with video_psnr_compression.m (frame reading, GOP classification, B-frame
% reference mapping, scale pre-calibration, video export, summary stats).
% All of that shared logic now lives in dedicated helper functions:
%   read_video_frames.m, classify_gop_frames.m, calibrate_initial_scales.m,
%   write_compressed_video.m, compute_summary_stats.m
% The remaining logic in this file - dividing the bit budget across I/P/B
% frames and the bitrate-error-driven scale control law - is what's
% actually UNIQUE to bitrate-targeted encoding (see update_scale_bitrate_control.m
% and next_frame_bit_target.m, which used to be copy-pasted 3x each below).

    if nargin >= 3 && ~isempty(pathname)
        addpath(pathname);
        % Add custom codec path
    end

    %% Step 1: Read Video Frames
    tic;
    [frames, numFrames, frameRate] = read_video_frames(fullVideoPath);
    fprintf('Total frames read: %d | Frame Rate: %.2f fps\n', numFrames, frameRate);

    %% Step 2: GOP Configuration & Frame Classification
    GOP = 9; refSpacing = 3;
    [~, refFrameIdx, iFrameIdx, pFrameIdx, bFrameIdx, bFramePastRef, bFrameFutureRef] = ...
        classify_gop_frames(numFrames, GOP, refSpacing);

    numI = length(iFrameIdx); numP = length(pFrameIdx); numB = length(bFrameIdx);

    %% Step 3: Budget Allocation
    T = dctmtx(8); blockSize = 16; searchRange = 8;
    userBitrate = userBitrateMbps * 1e6;
    weightI = 1.8; weightP = 1.0; weightB = 0.5;
    totalTargetBits = (userBitrate / frameRate) * numFrames;
    totalWeightPool = (numI * weightI) + (numP * weightP) + (numB * weightB);

    totalTargetBitsI = totalTargetBits * ((numI * weightI) / totalWeightPool);
    totalTargetBitsP = totalTargetBits * ((numP * weightP) / totalWeightPool);
    totalTargetBitsB = totalTargetBits * ((numB * weightB) / totalWeightPool);
    % I-frames get a higher per-frame weight since they carry no motion
    % compensation and are typically the most expensive to encode well

    targetBitsI = totalTargetBitsI / max(1, numI);
    targetBitsP = totalTargetBitsP / max(1, numP);
    targetBitsB = totalTargetBitsB / max(1, numB);

    %% Step 4: Pre-Calibration via Log-Linear Interpolation
    fprintf('\n--- Calibrating Initial Scales (Log-Linear Method) ---\n');
    [initScaleI, initScaleP, initScaleB] = calibrate_initial_scales(frames, T, blockSize, searchRange, ...
        iFrameIdx, pFrameIdx, bFrameIdx, refFrameIdx, bFramePastRef, bFrameFutureRef, ...
        @calibrate_scale_bitrate_loglinear, targetBitsI, targetBitsP, targetBitsB);
    % Bitrate mode: each frame type calibrates against its OWN bit target,
    % using the bitrate-targeted calibration function

    fprintf('Initial Scales -> I: %.3f | P: %.3f | B: %.3f\n', initScaleI, initScaleP, initScaleB);

    %% Step 5: Frame-by-Frame Encoding
    reconstructedFrames = cell(numFrames,1);
    psnrList = zeros(numFrames,1);
    bitsUsedPerFrame = zeros(numFrames,1);
    kpSmall = 0.03; kpMedium = 0.1; kpLarge = 0.2;

    % STAGE 1: I-Frames
    fprintf('\n--- Encoding Stage 1: All I-Frames ---\n');
    remainingBitsI = totalTargetBitsI; scale = initScaleI;
    for idx = 1:numI
        i = iFrameIdx(idx);
        targetThisFrame = next_frame_bit_target(remainingBitsI, numI, idx);
        oldScale = scale;

        [compressedSize, psnrVal, reconstructedRGB] = intra_compression(frames{i}, scale, T);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal;
        bitsUsedPerFrame(i) = compressedSize; remainingBitsI = remainingBitsI - compressedSize;

        scale = update_scale_bitrate_control(scale, compressedSize, targetThisFrame, kpSmall, kpMedium, kpLarge);

        print_bitrate_frame_progress(i, numFrames, 'I', compressedSize, targetThisFrame, psnrVal, oldScale, scale);
    end

    % STAGE 2: P-Frames
    fprintf('\n--- Encoding Stage 2: All P-Frames ---\n');
    remainingBitsP = totalTargetBitsP; scale = initScaleP;
    for idx = 1:numP
        i = pFrameIdx(idx);
        targetThisFrame = next_frame_bit_target(remainingBitsP, numP, idx);
        refPos = find(refFrameIdx == i);
        prevRecon = reconstructedFrames{refFrameIdx(refPos - 1)};
        oldScale = scale;

        [compressedSize, psnrVal, reconstructedRGB] = compress_p_frame(frames{i}, prevRecon, scale, T, blockSize, searchRange);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal;
        bitsUsedPerFrame(i) = compressedSize; remainingBitsP = remainingBitsP - compressedSize;

        scale = update_scale_bitrate_control(scale, compressedSize, targetThisFrame, kpSmall, kpMedium, kpLarge);

        print_bitrate_frame_progress(i, numFrames, 'P', compressedSize, targetThisFrame, psnrVal, oldScale, scale);
    end

    % STAGE 3: B-Frames
    fprintf('\n--- Encoding Stage 3: All B-Frames ---\n');
    remainingBitsB = totalTargetBitsB; scale = initScaleB;
    for k = 1:numB
        i = bFrameIdx(k);
        targetThisFrame = next_frame_bit_target(remainingBitsB, numB, k);
        pastRecon = reconstructedFrames{bFramePastRef(k)};
        futureRecon = reconstructedFrames{bFrameFutureRef(k)};
        oldScale = scale;

        [compressedSize, psnrVal, reconstructedRGB] = compress_b_frame(frames{i}, pastRecon, futureRecon, scale, T, blockSize, searchRange);
        reconstructedFrames{i} = reconstructedRGB; psnrList(i) = psnrVal;
        bitsUsedPerFrame(i) = compressedSize; remainingBitsB = remainingBitsB - compressedSize;

        scale = update_scale_bitrate_control(scale, compressedSize, targetThisFrame, kpSmall, kpMedium, kpLarge);

        print_bitrate_frame_progress(i, numFrames, 'B', compressedSize, targetThisFrame, psnrVal, oldScale, scale);
    end

    %% Step 6: Export & Final Results Display
    outputPath = write_compressed_video(reconstructedFrames, numFrames, frameRate, filename, pathname, 'compressed_bitrate');

    timeElapsed = toc / 60;
    [totalBits, achievedBitrate, avgPSNR, compressionRatio] = compute_summary_stats(bitsUsedPerFrame, psnrList, numFrames, frameRate, frames);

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

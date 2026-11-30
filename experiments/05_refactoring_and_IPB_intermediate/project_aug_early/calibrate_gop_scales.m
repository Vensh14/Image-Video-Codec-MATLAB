% Function definition: Calibrates initial quantization scale factors (I, P, B) for a given target metric (Bitrate or PSNR)
function [initScaleI, initScaleP, initScaleB] = calibrate_gop_scales(frames, GOP_indices, targetVal, mode, T, blockSize, searchRange)

    % Unpack frame type indices from structure
    iFrameIdx = GOP_indices.iFrameIdx;
    pFrameIdx = GOP_indices.pFrameIdx;
    bFrameIdx = GOP_indices.bFrameIdx;
    refFrameIdx = GOP_indices.refFrameIdx;
    bFramePastRef = GOP_indices.bFramePastRef;
    bFrameFutureRef = GOP_indices.bFrameFutureRef;

    numP = length(pFrameIdx);
    numB = length(bFrameIdx);

    % Define dynamic function handles for calibration based on control mode
    if strcmpi(mode, 'bitrate')
        calibFcn = @(fcn, target) calibrate_scale_bitrate_loglinear(fcn, target);
    elseif strcmpi(mode, 'psnr')
        calibFcn = @(fcn, target) calibrate_scale_psnr_loglinear(fcn, target);
    else
        error('Invalid calibration mode. Use ''bitrate'' or ''psnr''.');
    end

    %% 1. Calibrate I-Frame Scale & Reconstruct Sample
    sampleI = iFrameIdx(1);
    initScaleI = calibFcn(@(s) image_compression_intra(frames{sampleI}, s, T), targetVal);
    [~, ~, sampleI_Recon] = image_compression_intra(frames{sampleI}, initScaleI, T);

    %% 2. Calibrate P-Frame Scale & Reconstruct Sample
    if numP > 0
        sampleP = pFrameIdx(max(1, round(numP / 2)));
        refPos = find(refFrameIdx == sampleP);
        prevRef = refFrameIdx(refPos - 1);

        % Resolve previous reconstructed reference frame
        if prevRef == sampleI
            prevReconP = sampleI_Recon;
        else
            [~, ~, prevReconP] = image_compression_intra(frames{prevRef}, initScaleI, T);
        end

        % Calibrate P-frame scale
        initScaleP = calibFcn(@(s) compress_p_frame(frames{sampleP}, prevReconP, s, T, blockSize, searchRange), targetVal);
    else
        initScaleP = initScaleI;
    end

    %% 3. Calibrate B-Frame Scale
    if numB > 0
        sampleB_idx = max(1, round(numB / 2));
        sampleB = bFrameIdx(sampleB_idx);
        pastRef = bFramePastRef(sampleB_idx);
        futRef = bFrameFutureRef(sampleB_idx);

        % Resolve past reference reconstruction
        if pastRef == sampleI
            pastReconB = sampleI_Recon;
        else
            [~, ~, pastReconB] = image_compression_intra(frames{pastRef}, initScaleI, T);
        end

        % Resolve future reference reconstruction using calibrated P-scale
        [~, ~, futReconB] = compress_p_frame(frames{futRef}, pastReconB, initScaleP, T, blockSize, searchRange);

        % Calibrate B-frame scale
        initScaleB = calibFcn(@(s) compress_b_frame(frames{sampleB}, pastReconB, futReconB, s, T, blockSize, searchRange), targetVal);
    else
        initScaleB = initScaleP;
    end

% End function definition
end
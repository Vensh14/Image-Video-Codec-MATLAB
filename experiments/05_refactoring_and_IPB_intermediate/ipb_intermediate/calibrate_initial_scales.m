function [initScaleI, initScaleP, initScaleB] = calibrate_initial_scales(frames, T, blockSize, searchRange, iFrameIdx, pFrameIdx, bFrameIdx, refFrameIdx, bFramePastRef, bFrameFutureRef, calibrateFcn, targetI, targetP, targetB)

    % Count number of P frames and B frames
    numP = length(pFrameIdx);
    numB = length(bFrameIdx);

    % Select the first I frame as a sample for calibration
    sampleI = iFrameIdx(1);

    % Find the best I-frame scale that reaches the target
    initScaleI = calibrateFcn(@(s) intra_compression(frames{sampleI}, s, T), targetI);

    % Compress the sample I frame again using the selected scale
    % This reconstructed frame will be used as a reference frame
    [~, ~, sampleI_Recon] = intra_compression(frames{sampleI}, initScaleI, T);

    % Check whether P frames exist
    if numP > 0

        % Select a middle P frame as the sample
        sampleP = pFrameIdx(max(1, round(numP / 2)));

        % Find where this P frame appears in the reference frame list
        refPos = find(refFrameIdx == sampleP);

        % Get the previous reference frame used for this P frame
        prevRef = refFrameIdx(refPos - 1);

        % If previous reference is the I frame, use the already reconstructed I frame
        if prevRef == sampleI
            prevReconP = sampleI_Recon;
        else
            % Otherwise reconstruct the previous reference frame
            % using the I-frame scale (P is using a reconstructed reference)
            [~, ~, prevReconP] = intra_compression(frames{prevRef}, initScaleI, T);
        end

        % Find the best P-frame scale using the sample P frame
        initScaleP = calibrateFcn(@(s) compress_p_frame(frames{sampleP}, prevReconP, s, T, blockSize, searchRange), targetP);
    else
        % If there are no P frames, use the I-frame scale
        initScaleP = initScaleI;
    end

    % Check whether B frames exist
    if numB > 0
        % Select a middle B frame as the sample
        sampleB = bFrameIdx(max(1, round(numB / 2)));

        % Get the past and future reference frames of this B frame
        pastRef = bFramePastRef(max(1, round(numB / 2)));
        futRef = bFrameFutureRef(max(1, round(numB / 2)));

        % Reconstruct the past reference frame
        if pastRef == sampleI
            pastReconB = sampleI_Recon;
        else
            % Compress and reconstruct the past reference frame
            [~, ~, pastReconB] = intra_compression(frames{pastRef}, initScaleI, T);
        end

        % Reconstruct the future reference frame using P-frame compression
        [~, ~, futReconB] = compress_p_frame(frames{futRef}, pastReconB, initScaleP, T, blockSize, searchRange);

        % Find the best B-frame scale using the sample B frame
        initScaleB = calibrateFcn(@(s) compress_b_frame(frames{sampleB}, pastReconB, futReconB, s, T, blockSize, searchRange), targetB);
    else
        % If there are no B frames, use P-frame scale
        initScaleB = initScaleP;
    end
end

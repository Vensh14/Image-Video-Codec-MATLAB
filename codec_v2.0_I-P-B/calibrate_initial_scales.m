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

        % Select a middle B-frame as the calibration sample
        bSamplePos = max(1, round(numB / 2));
        sampleB = bFrameIdx(bSamplePos);

        % Get the actual past and future reference frame indices
        pastRef = bFramePastRef(bSamplePos);
        futRef  = bFrameFutureRef(bSamplePos);

        % ---------------------------------------------------------
        % Reconstruct P/I reference frames needed by the B-frame
        % ---------------------------------------------------------

        % ===== Past reference =====
        if ismember(pastRef, iFrameIdx)

            % Past reference is an I-frame
            [~, ~, pastReconB] = ...
                intra_compression(frames{pastRef}, initScaleI, T);

        elseif ismember(pastRef, pFrameIdx)

            % Past reference is a P-frame
            refPos = find(refFrameIdx == pastRef);

            % Previous reference of this P-frame
            previousRef = refFrameIdx(refPos - 1);

            % Reconstruct previous reference
            if ismember(previousRef, iFrameIdx)

            [~, ~, previousRecon] = ...
                intra_compression(frames{previousRef}, initScaleI, T);

            else
                error('More complex P-reference chain needs reconstruction.');
            end

            % Reconstruct the P-frame
            [~, ~, pastReconB] = ...
                compress_p_frame(frames{pastRef}, previousRecon, ...
                             initScaleP, T, blockSize, searchRange);
        end

        % ===== Future reference =====
        if ismember(futRef, iFrameIdx)

            % Future reference is an I-frame
            [~, ~, futReconB] = ...
                intra_compression(frames{futRef}, initScaleI, T);

        elseif ismember(futRef, pFrameIdx)

            % Future reference is a P-frame
            refPos = find(refFrameIdx == futRef);

            previousRef = refFrameIdx(refPos - 1);

            % Reconstruct previous reference
            if ismember(previousRef, iFrameIdx)

                [~, ~, previousRecon] = ...
                    intra_compression(frames{previousRef}, initScaleI, T);

            else
                error('More complex P-reference chain needs reconstruction.');
            end

            % Reconstruct future P-frame
            [~, ~, futReconB] = ...
                compress_p_frame(frames{futRef}, previousRecon, ...
                             initScaleP, T, blockSize, searchRange);
        end

        % ---------------------------------------------------------
        % Calibrate B-frame scale
        % ---------------------------------------------------------

        initScaleB = calibrateFcn( ...
            @(s) compress_b_frame( ...
                frames{sampleB}, ...
                pastReconB, ...
                futReconB, ...
                s, T, blockSize, searchRange), ...
            targetB);

    else

        % No B-frames
        initScaleB = initScaleP;

    end
end

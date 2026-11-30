function [compressedSizeBits, psnrVal, reconstructedRGB] = compress_b_frame(currFrame, pastFrame, futureFrame, scale, T, blockSize, searchRange)

    ycbcr_curr   = rgb2ycbcr(currFrame);
    ycbcr_past   = rgb2ycbcr(pastFrame);
    ycbcr_future = rgb2ycbcr(futureFrame);

    [originalRows, originalCols, ~] = size(ycbcr_curr);

    Y_curr  = ycbcr_curr(:,:,1);
    Cb_curr = ycbcr_curr(:,:,2);
    Cr_curr = ycbcr_curr(:,:,3);

    Y_past  = ycbcr_past(:,:,1);
    Cb_past = ycbcr_past(:,:,2);
    Cr_past = ycbcr_past(:,:,3);

    Y_future  = ycbcr_future(:,:,1);
    Cb_future = ycbcr_future(:,:,2);
    Cr_future = ycbcr_future(:,:,3);

    % ---- Chroma subsampling (4:2:0): halve Cb/Cr resolution for all three frames ----
    Cb_curr   = imresize(Cb_curr,   0.5, 'bilinear');
    Cr_curr   = imresize(Cr_curr,   0.5, 'bilinear');
    Cb_past   = imresize(Cb_past,   0.5, 'bilinear');
    Cr_past   = imresize(Cr_past,   0.5, 'bilinear');
    Cb_future = imresize(Cb_future, 0.5, 'bilinear');
    Cr_future = imresize(Cr_future, 0.5, 'bilinear');

    chromaBlockSize = blockSize / 2;
    % equals the DCT block size (8) when blockSize=16, so each chroma macroblock
    % is exactly one 8x8 residual block - no sub-block splitting needed for chroma

    Y_curr  = padarray(Y_curr,  [mod(blockSize-mod(size(Y_curr,1),blockSize),blockSize),  mod(blockSize-mod(size(Y_curr,2),blockSize),blockSize)],  'replicate', 'post');
    Y_past  = padarray(Y_past,  [mod(blockSize-mod(size(Y_past,1),blockSize),blockSize),  mod(blockSize-mod(size(Y_past,2),blockSize),blockSize)],  'replicate', 'post');
    Y_future = padarray(Y_future, [mod(blockSize-mod(size(Y_future,1),blockSize),blockSize),  mod(blockSize-mod(size(Y_future,2),blockSize),blockSize)],  'replicate', 'post');
    % Pad Y channels to a multiple of blockSize, as before

    Cb_curr = padarray(Cb_curr, [mod(chromaBlockSize-mod(size(Cb_curr,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cb_curr,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cr_curr = padarray(Cr_curr, [mod(chromaBlockSize-mod(size(Cr_curr,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cr_curr,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cb_past = padarray(Cb_past, [mod(chromaBlockSize-mod(size(Cb_past,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cb_past,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cr_past = padarray(Cr_past, [mod(chromaBlockSize-mod(size(Cr_past,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cr_past,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cb_future = padarray(Cb_future, [mod(chromaBlockSize-mod(size(Cb_future,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cb_future,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cr_future = padarray(Cr_future, [mod(chromaBlockSize-mod(size(Cr_future,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cr_future,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    % Pad chroma channels to a multiple of chromaBlockSize (their own, smaller, block size)

    [Q_Y, Q_C] = quantization_matrix(scale);

    [rows, cols] = size(Y_curr);
    [rowsC, colsC] = size(Cb_curr);
    % Separate dimensions for Y vs chroma, since they are now different sizes

    all_rle_Y  = {}; all_rle_Cb = {}; all_rle_Cr = {};
    Y_reconstructed  = zeros(size(Y_curr));
    Cb_reconstructed = zeros(size(Cb_curr));
    Cr_reconstructed = zeros(size(Cr_curr));
    motionBits = 0;

    for row = 1:blockSize:rows
        for col = 1:blockSize:cols

            currMB_Y = Y_curr(row:row+blockSize-1, col:col+blockSize-1);

            [dxPast, dyPast] = motion_estimate_three_step(currMB_Y, Y_past, row, col, blockSize, searchRange);
            [dxFuture, dyFuture] = motion_estimate_three_step(currMB_Y, Y_future, row, col, blockSize, searchRange);
            motionBits = motionBits + 32;

            matchedMB_Y_past   = Y_past(row+dyPast:row+dyPast+blockSize-1, col+dxPast:col+dxPast+blockSize-1);
            matchedMB_Y_future = Y_future(row+dyFuture:row+dyFuture+blockSize-1, col+dxFuture:col+dxFuture+blockSize-1);
            predictedMB_Y = (double(matchedMB_Y_past) + double(matchedMB_Y_future)) / 2;

            residual_Y = double(currMB_Y) - predictedMB_Y;

            reconMB_Y = zeros(blockSize, blockSize);
            for sr = 1:8:blockSize
                for sc = 1:8:blockSize
                    subY = residual_Y(sr:sr+7, sc:sc+7);
                    rleY = encode_residual_block(subY, Q_Y, T);
                    all_rle_Y{end+1} = rleY;
                    decY = decode_residual_block(rleY, Q_Y, T);
                    reconMB_Y(sr:sr+7, sc:sc+7) = decY;
                end
            end
            Y_reconstructed(row:row+blockSize-1, col:col+blockSize-1) = predictedMB_Y + reconMB_Y;

            % ---- Chroma: half-resolution block, reuse Y's motion vectors (halved) ----
            chromaRow = (row+1)/2;
            chromaCol = (col+1)/2;

            dxPastC = round(dxPast/2); dyPastC = round(dyPast/2);
            dxFutureC = round(dxFuture/2); dyFutureC = round(dyFuture/2);

            refRowPastC = max(1, min(chromaRow+dyPastC, rowsC-chromaBlockSize+1));
            refColPastC = max(1, min(chromaCol+dxPastC, colsC-chromaBlockSize+1));
            refRowFutureC = max(1, min(chromaRow+dyFutureC, rowsC-chromaBlockSize+1));
            refColFutureC = max(1, min(chromaCol+dxFutureC, colsC-chromaBlockSize+1));
            % Clamp so shifted chroma reference blocks never go outside the frame

            currMB_Cb = Cb_curr(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1);
            currMB_Cr = Cr_curr(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1);

            matchedMB_Cb_past   = Cb_past(refRowPastC:refRowPastC+chromaBlockSize-1, refColPastC:refColPastC+chromaBlockSize-1);
            matchedMB_Cb_future = Cb_future(refRowFutureC:refRowFutureC+chromaBlockSize-1, refColFutureC:refColFutureC+chromaBlockSize-1);
            matchedMB_Cr_past   = Cr_past(refRowPastC:refRowPastC+chromaBlockSize-1, refColPastC:refColPastC+chromaBlockSize-1);
            matchedMB_Cr_future = Cr_future(refRowFutureC:refRowFutureC+chromaBlockSize-1, refColFutureC:refColFutureC+chromaBlockSize-1);

            predictedMB_Cb = (double(matchedMB_Cb_past) + double(matchedMB_Cb_future)) / 2;
            predictedMB_Cr = (double(matchedMB_Cr_past) + double(matchedMB_Cr_future)) / 2;

            residual_Cb = double(currMB_Cb) - predictedMB_Cb;
            residual_Cr = double(currMB_Cr) - predictedMB_Cr;

            rleCb = encode_residual_block(residual_Cb, Q_C, T);
            rleCr = encode_residual_block(residual_Cr, Q_C, T);
            all_rle_Cb{end+1} = rleCb;
            all_rle_Cr{end+1} = rleCr;

            decCb = decode_residual_block(rleCb, Q_C, T);
            decCr = decode_residual_block(rleCr, Q_C, T);

            Cb_reconstructed(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1) = predictedMB_Cb + decCb;
            Cr_reconstructed(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1) = predictedMB_Cr + decCr;

        end
    end

    all_rle_Y  = vertcat(all_rle_Y{:});
    all_rle_Cb = vertcat(all_rle_Cb{:});
    all_rle_Cr = vertcat(all_rle_Cr{:});

    value_Y = all_rle_Y(:,1);
    unique_symbols = unique(value_Y);
    probabilities = histcounts(value_Y, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Y);
    dict_Y = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Y = fast_huffman_encode(value_Y, dict_Y);

    value_Cb = all_rle_Cb(:,1);
    unique_symbols = unique(value_Cb);
    probabilities = histcounts(value_Cb, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cb);
    dict_Cb = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cb = fast_huffman_encode(value_Cb, dict_Cb);

    value_Cr = all_rle_Cr(:,1);
    unique_symbols = unique(value_Cr);
    probabilities = histcounts(value_Cr, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cr);
    dict_Cr = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cr = fast_huffman_encode(value_Cr, dict_Cr);

    compressedSizeBits = length(encoded_data_Y) + length(encoded_data_Cb) + length(encoded_data_Cr) + motionBits;

    Y_reconstructed  = min(max(Y_reconstructed, 0), 255);
    Cb_reconstructed = min(max(Cb_reconstructed, 0), 255);
    Cr_reconstructed = min(max(Cr_reconstructed, 0), 255);

    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    % Upsample chroma back to full (Y) resolution before combining into RGB

    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;

    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);

    psnrVal = psnr(uint8(reconstructedRGB), uint8(currFrame));

end

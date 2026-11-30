function [compressedSizeBits, psnrVal, reconstructedRGB] = compress_b_frame(currFrame, pastFrame, futureFrame, scale, T, blockSize, searchRange)

    chromaBlockSize = blockSize / 2;

    [Y_curr,   Cb_curr,   Cr_curr,   originalRows, originalCols] = prepare_ycbcr_channels(currFrame,   blockSize, chromaBlockSize);
    [Y_past,   Cb_past,   Cr_past,   ~, ~]                       = prepare_ycbcr_channels(pastFrame,   blockSize, chromaBlockSize);
    [Y_future, Cb_future, Cr_future, ~, ~]                       = prepare_ycbcr_channels(futureFrame, blockSize, chromaBlockSize);

    [Q_Y, Q_C] = quantization_matrix(scale);

    [rows, cols] = size(Y_curr);
    [rowsC, colsC] = size(Cb_curr);

    all_rle_Y  = {}; all_rle_Cb = {}; all_rle_Cr = {};
    Y_reconstructed  = zeros(size(Y_curr));
    Cb_reconstructed = zeros(size(Cb_curr));
    Cr_reconstructed = zeros(size(Cr_curr));
    motionBits = 0;

    for row = 1:blockSize:rows
        for col = 1:blockSize:cols

            currMB_Y = Y_curr(row:row+blockSize-1, col:col+blockSize-1);

            [dxPast, dyPast] = motion_estimation(currMB_Y, Y_past, row, col, blockSize, searchRange);
            [dxFuture, dyFuture] = motion_estimation(currMB_Y, Y_future, row, col, blockSize, searchRange);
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

            chromaRow = (row+1)/2;
            chromaCol = (col+1)/2;

            dxPastC = round(dxPast/2); dyPastC = round(dyPast/2);
            dxFutureC = round(dxFuture/2); dyFutureC = round(dyFuture/2);

            refRowPastC = max(1, min(chromaRow+dyPastC, rowsC-chromaBlockSize+1));
            refColPastC = max(1, min(chromaCol+dxPastC, colsC-chromaBlockSize+1));
            refRowFutureC = max(1, min(chromaRow+dyFutureC, rowsC-chromaBlockSize+1));
            refColFutureC = max(1, min(chromaCol+dxFutureC, colsC-chromaBlockSize+1));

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

    [dict_Y,  encoded_data_Y]  = huffman_encode_channel(all_rle_Y(:,1));
    [dict_Cb, encoded_data_Cb] = huffman_encode_channel(all_rle_Cb(:,1));
    [dict_Cr, encoded_data_Cr] = huffman_encode_channel(all_rle_Cr(:,1));

    compressedSizeBits = length(encoded_data_Y) + length(encoded_data_Cb) + length(encoded_data_Cr) + motionBits;

    [reconstructedRGB, psnrVal] = finalize_reconstruction(Y_reconstructed, Cb_reconstructed, Cr_reconstructed, ...
        originalRows, originalCols, currFrame, true);
end

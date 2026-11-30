function [compressedSizeBits, psnrVal, reconstructedRGB] = compress_p_frame(currFrame, prevFrame, scale, T, blockSize, searchRange)

    ycbcr_curr = rgb2ycbcr(currFrame);
    ycbcr_prev = rgb2ycbcr(prevFrame);

    [originalRows, originalCols, ~] = size(ycbcr_curr);

    Y_curr  = ycbcr_curr(:,:,1);
    Cb_curr = ycbcr_curr(:,:,2);
    Cr_curr = ycbcr_curr(:,:,3);

    Y_prev  = ycbcr_prev(:,:,1);
    Cb_prev = ycbcr_prev(:,:,2);
    Cr_prev = ycbcr_prev(:,:,3);

    % ---- Chroma subsampling (4:2:0): halve Cb/Cr resolution before anything else ----
    Cb_curr = imresize(Cb_curr, 0.5, 'bilinear');
    Cr_curr = imresize(Cr_curr, 0.5, 'bilinear');
    Cb_prev = imresize(Cb_prev, 0.5, 'bilinear');
    Cr_prev = imresize(Cr_prev, 0.5, 'bilinear');

    chromaBlockSize = blockSize / 2;
    % e.g. blockSize=16 -> chromaBlockSize=8, which equals the DCT block size,
    % so each chroma macroblock is exactly one 8x8 residual block (no sub-splitting needed)

    Y_curr  = padarray(Y_curr,  [mod(blockSize-mod(size(Y_curr,1),blockSize),blockSize),  mod(blockSize-mod(size(Y_curr,2),blockSize),blockSize)],  'replicate', 'post');
    Y_prev  = padarray(Y_prev,  [mod(blockSize-mod(size(Y_prev,1),blockSize),blockSize),  mod(blockSize-mod(size(Y_prev,2),blockSize),blockSize)],  'replicate', 'post');

    Cb_curr = padarray(Cb_curr, [mod(chromaBlockSize-mod(size(Cb_curr,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cb_curr,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cr_curr = padarray(Cr_curr, [mod(chromaBlockSize-mod(size(Cr_curr,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cr_curr,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cb_prev = padarray(Cb_prev, [mod(chromaBlockSize-mod(size(Cb_prev,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cb_prev,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');
    Cr_prev = padarray(Cr_prev, [mod(chromaBlockSize-mod(size(Cr_prev,1),chromaBlockSize),chromaBlockSize), mod(chromaBlockSize-mod(size(Cr_prev,2),chromaBlockSize),chromaBlockSize)], 'replicate', 'post');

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
            [dx, dy] = motion_estimate_three_step(currMB_Y, Y_prev, row, col, blockSize, searchRange);
            motionBits = motionBits + 16;

            matchedMB_Y = Y_prev(row+dy:row+dy+blockSize-1, col+dx:col+dx+blockSize-1);
            residual_Y = double(currMB_Y) - double(matchedMB_Y);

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
            Y_reconstructed(row:row+blockSize-1, col:col+blockSize-1) = double(matchedMB_Y) + reconMB_Y;

            chromaRow = (row+1)/2;
            chromaCol = (col+1)/2;
            dxC = round(dx/2);
            dyC = round(dy/2);

            refRowC = chromaRow + dyC;
            refColC = chromaCol + dxC;
            refRowC = max(1, min(refRowC, rowsC - chromaBlockSize + 1));
            refColC = max(1, min(refColC, colsC - chromaBlockSize + 1));

            currMB_Cb = Cb_curr(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1);
            currMB_Cr = Cr_curr(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1);

            matchedMB_Cb = Cb_prev(refRowC:refRowC+chromaBlockSize-1, refColC:refColC+chromaBlockSize-1);
            matchedMB_Cr = Cr_prev(refRowC:refRowC+chromaBlockSize-1, refColC:refColC+chromaBlockSize-1);

            residual_Cb = double(currMB_Cb) - double(matchedMB_Cb);
            residual_Cr = double(currMB_Cr) - double(matchedMB_Cr);

            rleCb = encode_residual_block(residual_Cb, Q_C, T);
            rleCr = encode_residual_block(residual_Cr, Q_C, T);
            all_rle_Cb{end+1} = rleCb;
            all_rle_Cr{end+1} = rleCr;

            decCb = decode_residual_block(rleCb, Q_C, T);
            decCr = decode_residual_block(rleCr, Q_C, T);

            Cb_reconstructed(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1) = double(matchedMB_Cb) + decCb;
            Cr_reconstructed(chromaRow:chromaRow+chromaBlockSize-1, chromaCol:chromaCol+chromaBlockSize-1) = double(matchedMB_Cr) + decCr;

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

    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;

    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);

    psnrVal = psnr(uint8(reconstructedRGB), uint8(currFrame));

end

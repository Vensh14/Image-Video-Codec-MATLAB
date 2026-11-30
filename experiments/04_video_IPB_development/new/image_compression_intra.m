function [compressedSizeBits, psnrVal, reconstructedRGB] = image_compression_intra(rgb_Img, scale, T)

    ycbcr_Img = rgb2ycbcr(rgb_Img);
    % Convert to YCbCr, same as your original image codec

    [originalRows, originalCols, ~] = size(ycbcr_Img);
    % Save original size before padding, needed to crop later

    Y  = ycbcr_Img(:,:,1);
    Cb = ycbcr_Img(:,:,2);
    Cr = ycbcr_Img(:,:,3);
    % Split channels

    Cb = imresize(Cb, 0.5, 'bilinear');
    Cr = imresize(Cr, 0.5, 'bilinear');
    % Halve Cb/Cr resolution (4:2:0 subsampling) - Y stays full size

    Y  = padarray(Y,  [mod(8-mod(size(Y,1),8),8),  mod(8-mod(size(Y,2),8),8)],  'replicate', 'post');
    Cb = padarray(Cb, [mod(8-mod(size(Cb,1),8),8), mod(8-mod(size(Cb,2),8),8)], 'replicate', 'post');
    Cr = padarray(Cr, [mod(8-mod(size(Cr,1),8),8), mod(8-mod(size(Cr,2),8),8)], 'replicate', 'post');
    % Pad to a multiple of 8, same as before (block size = 8 for intra, no macroblock needed)

    [Q_Y, Q_C] = quantization_matrix(scale);
    % Reuse your existing quantization table function

    [rows, cols] = size(Y);
    % Frame dimensions after padding

    all_rle_Y  = {}; all_rle_Cb = {}; all_rle_Cr = {};
    % Empty containers to collect RLE data from every block

    Y_reconstructed  = zeros(size(Y));
    Cb_reconstructed = zeros(size(Cb));
    Cr_reconstructed = zeros(size(Cr));
    % Empty arrays to build up the reconstructed frame block by block
    % (needed immediately, since each block's prediction depends on
    %  already-reconstructed neighbors, not the original pixels)

    for row = 1:8:rows
        for col = 1:8:cols

            predictedBlock_Y = intra_predict_dc(Y_reconstructed, row, col, 8);
            % Predict this block from already-reconstructed neighbors (Y channel)

            actualBlock_Y = Y(row:row+7, col:col+7);
            % The real pixel values for this block

            residual_Y = double(actualBlock_Y) - predictedBlock_Y;
            % Residual = actual - predicted (small values, since prediction should be close)

            rle_Y = encode_residual_block(residual_Y, Q_Y, T);
            % Encode residual using the same function built for P/B frames

            all_rle_Y{end+1} = rle_Y;
            % Store this block's RLE data

            decodedResidual_Y = decode_residual_block(rle_Y, Q_Y, T);
            % Decode immediately - needed to reconstruct this block

            Y_reconstructed(row:row+7, col:col+7) = predictedBlock_Y + decodedResidual_Y;
            % Final reconstructed block = prediction + decoded residual
            % This block is now available as a neighbor for the NEXT block

        end
    end
    
    % ---- Cb/Cr channel loop (half resolution, separate bounds) ----
    [rowsC, colsC] = size(Cb);
    % Cb and Cr are now smaller than Y - need their own loop bounds

    for row = 1:8:rowsC
        for col = 1:8:colsC
            predictedBlock_Cb = intra_predict_dc(Cb_reconstructed, row, col, 8);
            actualBlock_Cb = Cb(row:row+7, col:col+7);
            residual_Cb = double(actualBlock_Cb) - predictedBlock_Cb;
            rle_Cb = encode_residual_block(residual_Cb, Q_C, T);
            all_rle_Cb{end+1} = rle_Cb;
            decodedResidual_Cb = decode_residual_block(rle_Cb, Q_C, T);
            Cb_reconstructed(row:row+7, col:col+7) = predictedBlock_Cb + decodedResidual_Cb;

            predictedBlock_Cr = intra_predict_dc(Cr_reconstructed, row, col, 8);
            actualBlock_Cr = Cr(row:row+7, col:col+7);
            residual_Cr = double(actualBlock_Cr) - predictedBlock_Cr;
            rle_Cr = encode_residual_block(residual_Cr, Q_C, T);
            all_rle_Cr{end+1} = rle_Cr;
            decodedResidual_Cr = decode_residual_block(rle_Cr, Q_C, T);
            Cr_reconstructed(row:row+7, col:col+7) = predictedBlock_Cr + decodedResidual_Cr;
        end
    end

    all_rle_Y  = vertcat(all_rle_Y{:});
    all_rle_Cb = vertcat(all_rle_Cb{:});
    all_rle_Cr = vertcat(all_rle_Cr{:});
    % Combine every block's residual RLE data into one matrix per channel

    % ---- Y channel ----
    value_Y = all_rle_Y(:,1);
    unique_symbols = unique(value_Y);
    probabilities = histcounts(value_Y, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Y);
    dict_Y = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Y = fast_huffman_encode(value_Y, dict_Y);
    % Reuse your existing safe-dict + fast-encode functions

    % ---- Cb channel ----
    value_Cb = all_rle_Cb(:,1);
    unique_symbols = unique(value_Cb);
    probabilities = histcounts(value_Cb, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cb);
    dict_Cb = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cb = fast_huffman_encode(value_Cb, dict_Cb);

    % ---- Cr channel ----
    value_Cr = all_rle_Cr(:,1);
    unique_symbols = unique(value_Cr);
    probabilities = histcounts(value_Cr, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cr);
    dict_Cr = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cr = fast_huffman_encode(value_Cr, dict_Cr);

    compressedSizeBits = length(encoded_data_Y) + length(encoded_data_Cb) + length(encoded_data_Cr);
    % Total bits (no motion vectors here - intra prediction has nothing to transmit
    % except the residual itself, since decoder derives the same prediction from
    % already-decoded neighbors)

    Y_reconstructed  = min(max(Y_reconstructed, 0), 255);
    
    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    % Upsample chroma back to full resolution before combining
    Cb_reconstructed = min(max(Cb_reconstructed, 0), 255);
    Cr_reconstructed = min(max(Cr_reconstructed, 0), 255);
    % Clip back into valid pixel range

    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;

    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);
    % Convert to RGB, crop off padding

    psnrVal = psnr(uint8(reconstructedRGB), uint8(rgb_Img));
    % Measure quality against the original image

end
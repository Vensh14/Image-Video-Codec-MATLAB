function [compressedSizeBits, psnrVal, reconstructedRGB] = intra_compression(rgb_Img, scale, T)
% IMAGE_COMPRESSION_INTRA  Intra-only (I-frame) codec: DC-prediction + DCT
% residual coding, no motion compensation.
%
% REFACTOR NOTE: channel prep, Huffman encoding, and final reconstruction
% now come from shared helper functions (prepare_ycbcr_channels.m,
% huffman_encode_channel.m, finalize_reconstruction.m) instead of being
% duplicated inline. The per-block intra-prediction loop is this function's
% own distinct logic and is unchanged.

    [Y, Cb, Cr, originalRows, originalCols] = prepare_ycbcr_channels(rgb_Img, 8, 8);
    % RGB -> YCbCr, 4:2:0 chroma subsample, pad every channel to a multiple of 8

    [Q_Y, Q_C] = quantization_matrix(scale);
    % Reuse existing quantization table function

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
            % Encode residual using the shared residual encoder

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
    % Cb and Cr are smaller than Y - need their own loop bounds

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

    [dict_Y,  encoded_data_Y]  = huffman_encode_channel(all_rle_Y(:,1));
    [dict_Cb, encoded_data_Cb] = huffman_encode_channel(all_rle_Cb(:,1));
    [dict_Cr, encoded_data_Cr] = huffman_encode_channel(all_rle_Cr(:,1));
    % Build Huffman dictionaries and encode each channel (was 18 lines of
    % copy-pasted unique/histcounts/dict/encode logic, now 3 function calls)

    compressedSizeBits = length(encoded_data_Y) + length(encoded_data_Cb) + length(encoded_data_Cr);
    % Total bits (no motion vectors here - intra prediction has nothing to transmit
    % except the residual itself, since decoder derives the same prediction from
    % already-decoded neighbors)

    [reconstructedRGB, psnrVal] = finalize_reconstruction(Y_reconstructed, Cb_reconstructed, Cr_reconstructed, ...
        originalRows, originalCols, rgb_Img, false);
    % clipChromaBeforeUpsample = false to preserve this function's original
    % clip-after-upsample ordering for the chroma planes
end

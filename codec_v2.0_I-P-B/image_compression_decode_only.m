function [reconstructedRGB, psnr_val, mae_val] = image_compression_decode_only(compressedData, rgb_Img, T)
% Decode-only version - takes the struct produced by image_compression_encode_only
% and reconstructs the image, without re-encoding anything from scratch.

    Q_Y = compressedData.Q_Y;
    Q_C = compressedData.Q_C;
    % Reuse the same quantization tables that were used to encode

    [table_Y, lenTable_Y, maxLen_Y] = build_huffman_table(compressedData.dict_Y);
    value_Y = fast_huffman_decode(compressedData.Y, table_Y, lenTable_Y, maxLen_Y, numel(compressedData.count_Y));
    % Huffman decode Y channel values back from the bitstream

    [table_Cb, lenTable_Cb, maxLen_Cb] = build_huffman_table(compressedData.dict_Cb);
    value_Cb = fast_huffman_decode(compressedData.Cb, table_Cb, lenTable_Cb, maxLen_Cb, numel(compressedData.count_Cb));
    % Same for Cb

    [table_Cr, lenTable_Cr, maxLen_Cr] = build_huffman_table(compressedData.dict_Cr);
    value_Cr = fast_huffman_decode(compressedData.Cr, table_Cr, lenTable_Cr, maxLen_Cr, numel(compressedData.count_Cr));
    % Same for Cr

    rle_Y  = [value_Y(:),  compressedData.count_Y(:)];
    rle_Cb = [value_Cb(:), compressedData.count_Cb(:)];
    rle_Cr = [value_Cr(:), compressedData.count_Cr(:)];
    % Rebuild [Value Count] RLE pairs using decoded values + stored counts

    Y_reconstructed = zeros(compressedData.Y_size);
    idxY = 1; blockIndex = 1;
    for row = 1:8:compressedData.Y_size(1)
        for col = 1:8:compressedData.Y_size(2)
            nY = compressedData.rle_lengths_Y(blockIndex);
            decoded_Y = decode_process(rle_Y(idxY:idxY+nY-1,:), Q_Y, T);
            Y_reconstructed(row:row+7, col:col+7) = decoded_Y;
            idxY = idxY + nY;
            blockIndex = blockIndex + 1;
        end
    end
    % Reconstruct Y channel block by block

    Cb_reconstructed = zeros(compressedData.Cb_size);
    idxCb = 1; blockIndex = 1;
    for row = 1:8:compressedData.Cb_size(1)
        for col = 1:8:compressedData.Cb_size(2)
            nCb = compressedData.rle_lengths_Cb(blockIndex);
            decoded_Cb = decode_process(rle_Cb(idxCb:idxCb+nCb-1,:), Q_C, T);
            Cb_reconstructed(row:row+7, col:col+7) = decoded_Cb;
            idxCb = idxCb + nCb;
            blockIndex = blockIndex + 1;
        end
    end
    % Reconstruct Cb channel block by block

    Cr_reconstructed = zeros(compressedData.Cr_size);
    idxCr = 1; blockIndex = 1;
    for row = 1:8:compressedData.Cr_size(1)
        for col = 1:8:compressedData.Cr_size(2)
            nCr = compressedData.rle_lengths_Cr(blockIndex);
            decoded_Cr = decode_process(rle_Cr(idxCr:idxCr+nCr-1,:), Q_C, T);
            Cr_reconstructed(row:row+7, col:col+7) = decoded_Cr;
            idxCr = idxCr + nCr;
            blockIndex = blockIndex + 1;
        end
    end
    % Reconstruct Cr channel block by block

    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    % Upsample chroma back to full (Y) resolution

    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;
    % Stack channels back into one YCbCr image

    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    reconstructedRGB = reconstructedRGB(1:compressedData.originalRows, 1:compressedData.originalCols, :);
    % Convert to RGB and crop off padding

    %psnr_val = psnr(uint8(reconstructedRGB), uint8(rgb_Img));
    % Measure quality against the original image
    psnr_val = calculate_psnr(rgb_Img, reconstructedRGB);
    mae_val = calculate_mae(rgb_Img, reconstructedRGB);

end

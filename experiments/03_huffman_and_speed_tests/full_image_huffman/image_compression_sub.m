function [compressedSize, psnr_val, reconstructedRGB] = image_compression_sub(rgb_Img, scale, T)

    % Convert RGB to YCbCr
    ycbcr_Img = rgb2ycbcr(rgb_Img);

    % Original image size
    [originalRows, originalCols, ~] = size(ycbcr_Img);
    %fprintf("Original image size: %d x %d\n", originalRows, originalCols);

    % Separate channels
    Y  = ycbcr_Img(:,:,1);
    Cb = ycbcr_Img(:,:,2);
    Cr = ycbcr_Img(:,:,3);

    % Chroma subsampling (4:2:0) — halve Cb and Cr resolution before encoding
    Cb = imresize(Cb, 0.5, 'bilinear');
    Cr = imresize(Cr, 0.5, 'bilinear');

    % Pad each channel to a multiple of 8
    Y  = padarray(Y,  [mod(8-mod(size(Y,1),8),8),  mod(8-mod(size(Y,2),8),8)],  'replicate', 'post');
    Cb = padarray(Cb, [mod(8-mod(size(Cb,1),8),8), mod(8-mod(size(Cb,2),8),8)], 'replicate', 'post');
    Cr = padarray(Cr, [mod(8-mod(size(Cr,1),8),8), mod(8-mod(size(Cr,2),8),8)], 'replicate', 'post');


    [Q_Y, Q_C] = quantization_matrix(scale);

    %% ================= Y Channel Encoding =================
    numBlocks_Y = (size(Y,1)/8) * (size(Y,2)/8);
    all_rle_Y = cell(numBlocks_Y,1);
    rle_lengths_Y = zeros(numBlocks_Y,1);
    blockIndex = 1;

    for row = 1:8:size(Y,1)
        for col = 1:8:size(Y,2)
            Y_block = Y(row:row+7, col:col+7);
            rle_Y = encode_process(Y_block, Q_Y, T);
            all_rle_Y{blockIndex} = rle_Y;
            rle_lengths_Y(blockIndex) = size(rle_Y,1);
            blockIndex = blockIndex + 1;
        end
    end
    all_rle_Y = vertcat(all_rle_Y{:});

    %% ================= Cb Channel Encoding =================
    numBlocks_Cb = (size(Cb,1)/8) * (size(Cb,2)/8);
    all_rle_Cb = cell(numBlocks_Cb,1);
    rle_lengths_Cb = zeros(numBlocks_Cb,1);
    blockIndex = 1;

    for row = 1:8:size(Cb,1)
        for col = 1:8:size(Cb,2)
            Cb_block = Cb(row:row+7, col:col+7);
            rle_Cb = encode_process(Cb_block, Q_C, T);
            all_rle_Cb{blockIndex} = rle_Cb;
            rle_lengths_Cb(blockIndex) = size(rle_Cb,1);
            blockIndex = blockIndex + 1;
        end
    end
    all_rle_Cb = vertcat(all_rle_Cb{:});

    %% ================= Cr Channel Encoding =================
    numBlocks_Cr = (size(Cr,1)/8) * (size(Cr,2)/8);
    all_rle_Cr = cell(numBlocks_Cr,1);
    rle_lengths_Cr = zeros(numBlocks_Cr,1);
    blockIndex = 1;

    for row = 1:8:size(Cr,1)
        for col = 1:8:size(Cr,2)
            Cr_block = Cr(row:row+7, col:col+7);
            rle_Cr = encode_process(Cr_block, Q_C, T);
            all_rle_Cr{blockIndex} = rle_Cr;
            rle_lengths_Cr(blockIndex) = size(rle_Cr,1);
            blockIndex = blockIndex + 1;
        end
    end
    all_rle_Cr = vertcat(all_rle_Cr{:});

    %% ================= Huffman Encoding =================
    % -------- Y Channel --------

    value_Y = all_rle_Y(:,1);
    count_Y = all_rle_Y(:,2);
    unique_symbols = unique(value_Y);
    probabilities = histcounts(value_Y,...
    [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Y);
    dict_Y = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Y = fast_huffman_encode(value_Y, dict_Y);

    % -------- Cb Channel --------
    value_Cb = all_rle_Cb(:,1);
    count_Cb = all_rle_Cb(:,2);
    unique_symbols = unique(value_Cb);
    probabilities = histcounts(value_Cb,...
    [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cb);
    dict_Cb = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cb = fast_huffman_encode(value_Cb, dict_Cb);

    % -------- Cr Channel --------
    value_Cr = all_rle_Cr(:,1);
    count_Cr = all_rle_Cr(:,2);
    unique_symbols = unique(value_Cr);
    probabilities = histcounts(value_Cr,...
    [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cr);
    dict_Cr = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cr = fast_huffman_encode(value_Cr, dict_Cr);


    %% ================= Compression Size =================

    compressedSize = length(encoded_data_Y)+ length(encoded_data_Cb)+ length(encoded_data_Cr);

    %% ================= Store Compressed Data =================

    compressedData.Y = encoded_data_Y;
    compressedData.Cb = encoded_data_Cb;
    compressedData.Cr = encoded_data_Cr;

    % Store counts
    compressedData.count_Y = count_Y;
    compressedData.count_Cb = count_Cb;
    compressedData.count_Cr = count_Cr;

    % Store Huffman dictionaries
    compressedData.dict_Y = dict_Y;
    compressedData.dict_Cb = dict_Cb;
    compressedData.dict_Cr = dict_Cr;

    % Store block information
    compressedData.rle_lengths_Y = rle_lengths_Y;
    compressedData.rle_lengths_Cb = rle_lengths_Cb;
    compressedData.rle_lengths_Cr = rle_lengths_Cr;

    compressedData.image_size = size(Y);

    save('compressedImage.mat','compressedData');

    % Huffman Decode values

    [table_Y, lenTable_Y, maxLen_Y] = build_huffman_table(compressedData.dict_Y);
    value_Y = fast_huffman_decode(compressedData.Y, table_Y, lenTable_Y, maxLen_Y, numel(compressedData.count_Y));
    [table_Cb, lenTable_Cb, maxLen_Cb] = build_huffman_table(compressedData.dict_Cb);
    value_Cb = fast_huffman_decode(compressedData.Cb, table_Cb, lenTable_Cb, maxLen_Cb, numel(compressedData.count_Cb));
    [table_Cr, lenTable_Cr, maxLen_Cr] = build_huffman_table(compressedData.dict_Cr);
    value_Cr = fast_huffman_decode(compressedData.Cr, table_Cr, lenTable_Cr, maxLen_Cr, numel(compressedData.count_Cr));


    % Rebuild RLE [Value Count]

    rle_Y = [value_Y(:), compressedData.count_Y(:)];
    rle_Cb = [value_Cb(:), compressedData.count_Cb(:)];
    rle_Cr = [value_Cr(:), compressedData.count_Cr(:)];

    %% ================= Y Reconstruction =================
    Y_reconstructed = zeros(size(Y));
    idxY = 1; blockIndex = 1;
    for row = 1:8:size(Y,1)
        for col = 1:8:size(Y,2)
            nY = rle_lengths_Y(blockIndex);
            decoded_Y = decode_process(rle_Y(idxY:idxY+nY-1,:), Q_Y, T);
            Y_reconstructed(row:row+7, col:col+7) = decoded_Y;
            idxY = idxY + nY;
            blockIndex = blockIndex + 1;
        end
    end

    %% ================= Cb Reconstruction =================
    Cb_reconstructed = zeros(size(Cb));
    idxCb = 1; blockIndex = 1;
    for row = 1:8:size(Cb,1)
        for col = 1:8:size(Cb,2)
            nCb = rle_lengths_Cb(blockIndex);
            decoded_Cb = decode_process(rle_Cb(idxCb:idxCb+nCb-1,:), Q_C, T);
            Cb_reconstructed(row:row+7, col:col+7) = decoded_Cb;
            idxCb = idxCb + nCb;
            blockIndex = blockIndex + 1;
        end
    end

    %% ================= Cr Reconstruction =================
    Cr_reconstructed = zeros(size(Cr));
    idxCr = 1; blockIndex = 1;
    for row = 1:8:size(Cr,1)
        for col = 1:8:size(Cr,2)
            nCr = rle_lengths_Cr(blockIndex);
            decoded_Cr = decode_process(rle_Cr(idxCr:idxCr+nCr-1,:), Q_C, T);
            Cr_reconstructed(row:row+7, col:col+7) = decoded_Cr;
            idxCr = idxCr + nCr;
            blockIndex = blockIndex + 1;
        end
    end

    %% ================= Convert Back RGB =================
    % Upsample chroma channels back to full (Y) resolution before recombining
    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');

    reconstructedYCbCr(:,:,1)=Y_reconstructed;
    reconstructedYCbCr(:,:,2)=Cb_reconstructed;
    reconstructedYCbCr(:,:,3)=Cr_reconstructed;

    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);

    psnr_val = psnr(uint8(reconstructedRGB), uint8(rgb_Img));
end
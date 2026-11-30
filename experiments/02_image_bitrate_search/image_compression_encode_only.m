function [compressedSize, compressedData] = image_compression_encode_only(rgb_Img, scale, T)
% Encode-only version - does DCT/quantize/RLE/Huffman encode, but skips decode.
% Returns compressedSize AND a struct with everything needed to decode later,
% so a caller (like compress_to_bitrate) never has to re-encode to get the decode data.

    ycbcr_Img = rgb2ycbcr(rgb_Img);
    % Convert RGB to YCbCr

    [originalRows, originalCols, ~] = size(ycbcr_Img);
    % Save original size, needed later to crop after decoding

    Y  = ycbcr_Img(:,:,1);
    Cb = ycbcr_Img(:,:,2);
    Cr = ycbcr_Img(:,:,3);
    % Split into channels

    Cb = imresize(Cb, 0.5, 'bilinear');
    Cr = imresize(Cr, 0.5, 'bilinear');
    % Chroma subsampling (4:2:0)

    Y  = padarray(Y,  [mod(8-mod(size(Y,1),8),8),  mod(8-mod(size(Y,2),8),8)],  'replicate', 'post');
    Cb = padarray(Cb, [mod(8-mod(size(Cb,1),8),8), mod(8-mod(size(Cb,2),8),8)], 'replicate', 'post');
    Cr = padarray(Cr, [mod(8-mod(size(Cr,1),8),8), mod(8-mod(size(Cr,2),8),8)], 'replicate', 'post');
    % Pad each channel to a multiple of 8

    [Q_Y, Q_C] = quantization_matrix(scale);
    % Get quantization tables for this scale - needed again later for decode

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
            % Store how many RLE pairs this block produced - decode needs this to split blocks apart again
            blockIndex = blockIndex + 1;
        end
    end
    all_rle_Y = vertcat(all_rle_Y{:});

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
    % Same encoding process for Cb channel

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
    % Same encoding process for Cr channel

    value_Y = all_rle_Y(:,1);
    count_Y = all_rle_Y(:,2);
    unique_symbols = unique(value_Y);
    probabilities = histcounts(value_Y, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Y);
    dict_Y = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Y = fast_huffman_encode(value_Y, dict_Y);
    % Huffman encode Y channel values, keep count column and dict for decode

    value_Cb = all_rle_Cb(:,1);
    count_Cb = all_rle_Cb(:,2);
    unique_symbols = unique(value_Cb);
    probabilities = histcounts(value_Cb, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cb);
    dict_Cb = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cb = fast_huffman_encode(value_Cb, dict_Cb);
    % Same for Cb channel

    value_Cr = all_rle_Cr(:,1);
    count_Cr = all_rle_Cr(:,2);
    unique_symbols = unique(value_Cr);
    probabilities = histcounts(value_Cr, [unique_symbols; max(unique_symbols)+1]);
    probabilities = probabilities / length(value_Cr);
    dict_Cr = create_huffman_dict_safe(unique_symbols, probabilities);
    encoded_data_Cr = fast_huffman_encode(value_Cr, dict_Cr);
    % Same for Cr channel

    compressedSize = length(encoded_data_Y) + length(encoded_data_Cb) + length(encoded_data_Cr);
    % Total compressed size - used by the search loop to compare against target

    compressedData.Y = encoded_data_Y;
    compressedData.Cb = encoded_data_Cb;
    compressedData.Cr = encoded_data_Cr;
    % Store the encoded bitstreams themselves

    compressedData.count_Y = count_Y;
    compressedData.count_Cb = count_Cb;
    compressedData.count_Cr = count_Cr;
    % Store RLE count columns (not Huffman-coded, needed to rebuild RLE pairs)

    compressedData.dict_Y = dict_Y;
    compressedData.dict_Cb = dict_Cb;
    compressedData.dict_Cr = dict_Cr;
    % Store Huffman dictionaries, needed to decode the bitstreams

    compressedData.rle_lengths_Y = rle_lengths_Y;
    compressedData.rle_lengths_Cb = rle_lengths_Cb;
    compressedData.rle_lengths_Cr = rle_lengths_Cr;
    % Store per-block RLE lengths, needed to split reconstructed values back into blocks

    compressedData.Y_size = size(Y);
    compressedData.Cb_size = size(Cb);
    compressedData.Cr_size = size(Cr);
    % Store padded channel sizes, needed to size reconstruction arrays correctly

    compressedData.originalRows = originalRows;
    compressedData.originalCols = originalCols;
    % Store original (pre-padding) size, needed to crop after reconstruction

    compressedData.Q_Y = Q_Y;
    compressedData.Q_C = Q_C;
    % Store quantization tables used, needed again during decode

end

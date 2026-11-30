% Function definition: performs full image encoding pipeline (4:2:0 subsampling, block DCT, quantization, RLE, Huffman)
function [compressedSizeBits, compressedData] = image_compression_encode_only(rgb_Img, scale, T)
% Encode-only version - takes an RGB image and returns total size in bits and compressed data struct.

    % Step 1: Pre-process image (convert to YCbCr, subsample chroma by 50%, and pad to multiples of 8)
    [channels, paddedSizes, originalRows, originalCols] = prepare_image_channels(rgb_Img);
    
    % Generate 8x8 quantization matrices for Luma (Q_Y) and Chroma (Q_C) based on scale factor
    [Q_Y, Q_C] = quantization_matrix(scale);
    % Assign quantization matrices into cell array corresponding to Y, Cb, Cr
    Q_mats = {Q_Y, Q_C, Q_C};

    % Initialize output struct to store all compressed components
    compressedData = struct();
    % Store original image height in output struct
    compressedData.originalRows = originalRows;
    % Store original image width in output struct
    compressedData.originalCols = originalCols;
    % Store Luma quantization matrix in output struct
    compressedData.Q_Y = Q_Y;
    % Store Chroma quantization matrix in output struct
    compressedData.Q_C = Q_C;

    % Store padded channel sizes in output struct
    compressedData.Y_size  = paddedSizes{1};
    compressedData.Cb_size = paddedSizes{2};
    compressedData.Cr_size = paddedSizes{3};

    % Names used for struct fields corresponding to channels [Y, Cb, Cr]
    bitstreamFields = {'Y', 'Cb', 'Cr'};
    dictFields      = {'dict_Y', 'dict_Cb', 'dict_Cr'};
    countFields     = {'count_Y', 'count_Cb', 'count_Cr'};
    rleLenFields    = {'rle_lengths_Y', 'rle_lengths_Cb', 'rle_lengths_Cr'};

    % Loop over Y (c=1), Cb (c=2), and Cr (c=3) channels
    for c = 1:3
        % Step 2: Block-wise encoding (DCT -> Quantization -> Zigzag -> RLE)
        [all_rle, rle_lengths] = process_blocks_encode(channels{c}, Q_mats{c}, T);

        % Step 3: Entropy coding (Huffman encoding on RLE symbols)
        [encoded_data, dict, count] = encode_huffman_channel(all_rle);

        % Dynamically populate output struct with channel results
        compressedData.(bitstreamFields{c}) = encoded_data;
        compressedData.(dictFields{c})      = dict;
        compressedData.(countFields{c})     = count;
        compressedData.(rleLenFields{c})    = rle_lengths;
    end

    % Calculate total compressed size in bits by summing bitstream lengths of Y, Cb, and Cr
    compressedSizeBits = length(compressedData.Y) + length(compressedData.Cb) + length(compressedData.Cr);
end
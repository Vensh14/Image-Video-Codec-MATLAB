% Function definition: performs full decoding pass (Huffman decode, RLE decode, inverse quantization, IDCT) from compressed structure
function [reconstructedRGB, psnr_val] = image_compression_decode_only(compressedData, rgb_Img, T)
% Decode-only version - takes the struct produced by image_compression_encode_only
% and reconstructs the image, without re-encoding anything from scratch.

    % Extract Luma and Chroma quantization matrices stored in compressed structure
    Q_mats = {compressedData.Q_Y, compressedData.Q_C, compressedData.Q_C};
    
    % Bundle stored Huffman bitstreams into a cell list for Y, Cb, Cr
    bitstreams = {compressedData.Y, compressedData.Cb, compressedData.Cr};
    % Bundle stored Huffman dictionaries into a cell list
    dicts      = {compressedData.dict_Y, compressedData.dict_Cb, compressedData.dict_Cr};
    % Bundle stored RLE count vectors into a cell list
    counts     = {compressedData.count_Y, compressedData.count_Cb, compressedData.count_Cr};
    % Bundle stored RLE block lengths into a cell list
    rleLens    = {compressedData.rle_lengths_Y, compressedData.rle_lengths_Cb, compressedData.rle_lengths_Cr};
    % Bundle stored channel dimensions into a cell list
    channelSizes = {compressedData.Y_size, compressedData.Cb_size, compressedData.Cr_size};
    
    % Pre-allocate cell array to store reconstructed Y, Cb, and Cr spatial matrices
    reconstructedChannels = cell(1, 3);
    
    % Loop through Y, Cb, and Cr channels using cell array iteration
    for c = 1:3
        % Step 1: Decode Huffman bitstream back to [Value, Count] RLE pair matrix
        rlePairs = decode_huffman_channel(bitstreams{c}, dicts{c}, counts{c});
        
        % Step 2: Perform block-wise inverse processing (RLE decode, dequantize, IDCT)
        reconstructedChannels{c} = process_blocks_decode(rlePairs, rleLens{c}, channelSizes{c}, Q_mats{c}, T);
    end
    
    % Unpack reconstructed channels from cell list
    Y_reconstructed  = reconstructedChannels{1};
    Cb_reconstructed = reconstructedChannels{2};
    Cr_reconstructed = reconstructedChannels{3};
    
    % Upsample Cb chroma channel spatially to match full Luma (Y) resolution using bilinear interpolation
    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    % Upsample Cr chroma channel spatially to match full Luma (Y) resolution using bilinear interpolation
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    
    % Combine reconstructed Y channel into channel 1 of 3D array
    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    % Combine reconstructed Cb channel into channel 2 of 3D array
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    % Combine reconstructed Cr channel into channel 3 of 3D array
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;
    
    % Convert reconstructed YCbCr 8-bit unsigned integer array into RGB space
    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    % Crop off boundary padding to restore original image dimensions
    reconstructedRGB = reconstructedRGB(1:compressedData.originalRows, 1:compressedData.originalCols, :);
    
    % Calculate Peak Signal-to-Noise Ratio (PSNR) quality metric between original and reconstructed RGB images
    psnr_val = psnr(uint8(reconstructedRGB), uint8(rgb_Img));
end
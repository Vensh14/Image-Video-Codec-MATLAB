% Function definition: performs intra-frame spatial prediction, residual block encoding/decoding, and Huffman entropy coding for I-frames
function [compressedSizeBits, psnrVal, reconstructedRGB] = image_compression_intra(rgb_Img, scale, T)

    % Step 1: Convert image to YCbCr, apply 4:2:0 chroma subsampling, and pad boundaries
    [channels, ~, originalRows, originalCols] = prepare_image_channels(rgb_Img);
    
    % Generate 8x8 quantization matrices for Luma (Q_Y) and Chroma (Q_C)
    [Q_Y, Q_C] = quantization_matrix(scale);
    % Assign quantization tables to corresponding channel positions
    Q_mats = {Q_Y, Q_C, Q_C};
    
    % Cell array to store combined RLE matrices for Y, Cb, Cr channels
    all_rle_channels = cell(1, 3);
    % Cell array to store reconstructed spatial channels
    reconstructedChannels = cell(1, 3);
    
    % Loop over Y (c=1), Cb (c=2), and Cr (c=3) channels
    for c = 1:3
        % Extract current padded spatial channel matrix
        channelMat = channels{c};
        % Extract quantization matrix for current channel
        Q = Q_mats{c};
        % Get padded dimensions of current channel
        [rows, cols] = size(channelMat);
        
        % Pre-allocate cell array for collecting block RLE matrices
        all_rle = {};
        % Pre-allocate matrix to store reconstructed pixels for intra prediction dependency
        channel_reconstructed = zeros(rows, cols);
        
        % Loop over 8x8 blocks vertically
        for row = 1:8:rows
            % Loop over 8x8 blocks horizontally
            for col = 1:8:cols
                % Compute DC intra prediction for current block from reconstructed neighbors
                predictedBlock = intra_predict(channel_reconstructed, row, col, 8);
                % Crop actual pixel block
                actualBlock = channelMat(row:row+7, col:col+7);
                % Compute residual error matrix by subtracting prediction from actual block
                residual = double(actualBlock) - predictedBlock;
                
                % Encode residual block using DCT, quantization, zigzag scan, and RLE
                rle_block = encode_block(residual, Q, T);
                % Append block RLE matrix to cell list
                all_rle{end+1} = rle_block;
                
                % Decode residual block immediately using inverse RLE, dequantization, and IDCT
                decodedResidual = decode_block(rle_block, Q, T);
                % Reconstruct block by adding prediction to decoded residual
                channel_reconstructed(row:row+7, col:col+7) = double(predictedBlock) + double(decodedResidual);
            end
        end
        
        % Store combined RLE data matrix for current channel
        all_rle_channels{c} = vertcat(all_rle{:});
        % Store reconstructed spatial matrix for current channel
        reconstructedChannels{c} = channel_reconstructed;
    end
    
    % Variable to accumulate total frame size in bits
    compressedSizeBits = 0;
    
    % Perform Huffman encoding for Y, Cb, Cr channels in a loop
    for c = 1:3
        % Encode current channel RLE matrix into Huffman bitstream
        [encoded_data, ~, ~] = encode_huffman_channel(all_rle_channels{c});
        % Accumulate bitstream size into total compressed size
        compressedSizeBits = compressedSizeBits + length(encoded_data);
    end
    
    % Unpack reconstructed channels
    Y_reconstructed  = reconstructedChannels{1};
    Cb_reconstructed = reconstructedChannels{2};
    Cr_reconstructed = reconstructedChannels{3};
    
    % Clamp Y channel reconstructed values to valid pixel intensity bounds [0, 255]
    Y_reconstructed = min(max(Y_reconstructed, 0), 255);
    
    % Upsample Cb channel back to match full Luma (Y) spatial resolution using bilinear interpolation
    Cb_reconstructed = imresize(Cb_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    % Upsample Cr channel back to match full Luma (Y) spatial resolution using bilinear interpolation
    Cr_reconstructed = imresize(Cr_reconstructed, [size(Y_reconstructed,1), size(Y_reconstructed,2)], 'bilinear');
    
    % Clamp Cb reconstructed values to valid pixel intensity bounds [0, 255]
    Cb_reconstructed = min(max(Cb_reconstructed, 0), 255);
    % Clamp Cr reconstructed values to valid pixel intensity bounds [0, 255]
    Cr_reconstructed = min(max(Cr_reconstructed, 0), 255);
    
    % Combine reconstructed channels into YCbCr 3D array
    reconstructedYCbCr(:,:,1) = Y_reconstructed;
    reconstructedYCbCr(:,:,2) = Cb_reconstructed;
    reconstructedYCbCr(:,:,3) = Cr_reconstructed;
    
    % Convert reconstructed YCbCr array back to RGB color space
    reconstructedRGB = ycbcr2rgb(uint8(reconstructedYCbCr));
    % Crop off boundary padding to restore original frame spatial size
    reconstructedRGB = reconstructedRGB(1:originalRows, 1:originalCols, :);
    
    % Compute Peak Signal-to-Noise Ratio (PSNR) quality metric between original and reconstructed RGB image
    psnrVal = psnr(uint8(reconstructedRGB), uint8(rgb_Img));
end
% Unified function: decodes image pixel blocks or video residual blocks
function reconstructed_block = decode_block(decoded_rle, Q, T, isResidual)
    % Default parameter: if isResidual is omitted, treat as Image mode
    if nargin < 4
        isResidual = false;
    end
    
    % Step 1: Run-Length Decoding (RLE -> 1D vector)
    r_zigzag_vector = rle_decode(decoded_rle);
    
    % Step 2: Reverse Zigzag Scan (1D vector -> 8x8 matrix)
    r_quantized_block = reverse_zigzag(r_zigzag_vector);
    
    % Step 3: Dequantization
    r_dct_block = r_quantized_block .* Q;
    
    % Step 4: Inverse Discrete Cosine Transform (IDCT)
    reconstructed_block = T' * r_dct_block * T;
    
    % Step 5: Level Shift & Cast (Only for Image/I-Frame blocks)
    if ~isResidual
        reconstructed_block = reconstructed_block + 128;
        reconstructed_block = uint8(round(reconstructed_block));
    end
end
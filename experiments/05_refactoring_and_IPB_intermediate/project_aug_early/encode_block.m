% Unified function: encodes spatial pixel blocks or motion residual blocks
function rle_encoded = encode_block(block, Q, T, isResidual)
    % Set default argument: if isResidual is omitted, assume false (Image mode)
    if nargin < 4
        isResidual = false; 
    end

    % Convert block to double precision
    block = double(block);
    
    % Level-shift raw pixel values to [-128, 127]. Skip shift for video residuals!
    if ~isResidual
        block = block - 128;
    end
    
    % Apply 2D DCT using transformation matrix T
    dct_Block = T * block * T';
    
    % Quantization
    quantized_Block = round(dct_Block ./ Q);
    
    % Zigzag scanning
    zigzag_vector = zigzag(quantized_Block);
    
    % Run-Length Encoding
    rle_encoded = rle_encode(zigzag_vector);
end
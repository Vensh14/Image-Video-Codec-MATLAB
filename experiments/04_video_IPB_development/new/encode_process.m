function rle_encoded = encode_process(block, Q, T)

%function [encoded_count, encoded_value, dict_count, dict_value] = encode_process(block, Q)

    % Convert block to double for calculations
    block = double(block);

    % Shift pixel values from [0,255] to [-128,127]
    block = block - 128;

    % Apply 2-D DCT
    %dct_Block = dct2(block);
    dct_Block = T * block * T';

    % Quantization
    quantized_Block = round(dct_Block ./ Q);

    % Zigzag scan
    zigzag_vector = zigzag(quantized_Block);

    %% 2. Run-Length Encoding (Forward)
    % Compresses the 64 elements into flat [Value, Count, Value, Count...] pairs
    rle_encoded = rle_encode(zigzag_vector);
    
end
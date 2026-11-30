function rle_encoded = encode_residual_block(block, Q, T)
    block = double(block);
    dct_Block = T * block * T';
    quantized_Block = round(dct_Block ./ Q);
    zigzag_vector = zigzag(quantized_Block);
    rle_encoded = rle_encode(zigzag_vector);
end
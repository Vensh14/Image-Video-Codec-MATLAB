function reconstructed_block = decode_residual_block(decoded_rle, Q, T)
    r_zigzag_vector = rle_decode(decoded_rle);
    r_quantized_block = reverse_zigzag(r_zigzag_vector);
    r_dct_block = r_quantized_block .* Q;
    reconstructed_block = T' * r_dct_block * T;
end
function reconstructed_block = decode_process(decoded_rle, Q, T)
       
    % Run-Length Decoding
    r_zigzag_vector = rle_decode(decoded_rle);

    % Convert vector back to 8x8
    r_quantized_block = reverse_zigzag(r_zigzag_vector);

    % Dequantization
    r_dct_block = r_quantized_block .* Q;

    % Inverse DCT
    %reconstructed_block = idct2(r_dct_block);

    reconstructed_block = T' * r_dct_block * T;

    % Shift pixels back
    reconstructed_block = reconstructed_block + 128;

    % Convert to uint8
    reconstructed_block = uint8(round(reconstructed_block));

end
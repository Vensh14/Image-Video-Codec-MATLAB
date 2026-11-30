function reconstructed_block = decode_process(encoded_data, dict, Q)



%function reconstructed_block = decode_process(encoded_count, encoded_value, dict_count, dict_value, Q)
    %{
    % Huffman Decoding (MATLAB built-in)
    decoded_vector = huffmandeco(encoded_data, dict);

    % Convert vector back to RLE matrix
    decoded_rle = reshape(decoded_vector, 2, [])';
    fprintf("Original");
    disp(decoded_rle);
    %}



    %{
    decoded_count = huffmandeco(encoded_count, dict_count);

    decoded_value = huffmandeco(encoded_value, dict_value);

    decoded_rle = [decoded_count decoded_value];
    %}

    decoded_rle = huffmandeco(encoded_data, dict);
    
    % Run-Length Decoding
    r_zigzag_vector = rle_decode(decoded_rle);

    % Convert vector back to 8x8
    r_quantized_block = reverse_zigzag(r_zigzag_vector);

    % Dequantization
    r_dct_block = r_quantized_block .* Q;

    % Inverse DCT
    reconstructed_block = idct2(r_dct_block);

    % Shift pixels back
    reconstructed_block = reconstructed_block + 128;

    % Convert to uint8
    reconstructed_block = uint8(round(reconstructed_block));

end
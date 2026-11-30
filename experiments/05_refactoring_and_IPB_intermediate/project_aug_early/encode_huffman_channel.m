% Helper Function: Encodes symbol values of an RLE matrix into a Huffman bitstream
function [encodedBits, dict, counts] = encode_huffman_channel(rleMatrix)
    % Extract symbol values column from RLE matrix
    value = rleMatrix(:, 1);
    % Extract symbol count column from RLE matrix
    counts = rleMatrix(:, 2);
    
    % Identify unique symbols present in the channel vector
    unique_symbols = unique(value);
    % Calculate symbol occurrence frequencies using histogram binning
    probabilities = histcounts(value, [unique_symbols; max(unique_symbols)+1]);
    % Normalize counts to derive symbol probability distribution
    probabilities = probabilities / length(value);
    
    % Generate safe Huffman dictionary for unique symbols
    dict = create_huffman_dict_safe(unique_symbols, probabilities);
    % Perform fast Huffman encoding of symbol values into binary bitstream
    encodedBits = fast_huffman_encode(value, dict);
end
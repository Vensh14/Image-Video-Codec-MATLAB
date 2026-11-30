% Helper Function: Decodes Huffman bitstream and reconstructs RLE pair matrix
function rlePairs = decode_huffman_channel(encodedBits, dict, counts)
    % Build fast decoding lookup tables from stored Huffman dictionary
    [table, lenTable, maxLen] = build_huffman_table(dict);
    % Fast-decode binary bitstream back into original symbol values
    values = fast_huffman_decode(encodedBits, table, lenTable, maxLen, numel(counts));
    % Re-assemble symbol values and count vector back into [Value, Count] RLE pairs
    rlePairs = [values(:), counts(:)];
end
function values = fast_huffman_decode(bitstream, table, lenTable, maxLen, numSymbols)
    if maxLen == 0
        % Trivial case — every value is the same symbol, no bits to read
        values = repmat(table, numSymbols, 1);
        return;
    end
    bitstream = uint32(bitstream(:)');
    padded = [bitstream, zeros(1, maxLen, 'uint32')];
    values = zeros(numSymbols, 1);

    pos = uint32(1);
    n = 1;

    % Precompute an initial window using bitshift instead of multiply
    window = uint32(0);
    for k = 1:maxLen
        window = bitshift(window, 1) + padded(k);
    end
    nextBit = maxLen + 1;

    while n <= numSymbols
        idx = window + 1;
        sym = table(idx);
        len = lenTable(idx);
        values(n) = sym;

        % Slide the window forward by 'len' bits using bit ops
        for k = 1:len
            newBit = uint32(0);
            if nextBit <= numel(padded)
                newBit = padded(nextBit);
            end
            window = bitand(bitshift(window,1) + newBit, uint32(2^maxLen - 1));
            nextBit = nextBit + 1;
        end
        n = n + 1;
    end
end
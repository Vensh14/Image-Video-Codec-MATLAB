% Function definition: rapidly decodes a binary bitstream back into symbol values using precomputed lookup tables
function values = fast_huffman_decode(bitstream, table, lenTable, maxLen, numSymbols)

    % Check if maxLen is 0, which signals the trivial case where only 1 unique symbol exists
    if maxLen == 0
        % Trivial case — every value is the same symbol, no bits to read
        % Fill the output array with the single known symbol repeated 'numSymbols' times
        values = repmat(table, numSymbols, 1);
        % Early exit from function
        return;
    % End conditional check for trivial single-symbol decoding
    end
    
    % Convert input bitstream vector into a 1D row vector of 32-bit unsigned integers
    bitstream = uint32(bitstream(:)');
    
    % Zero-pad the end of bitstream by maxLen bits to prevent out-of-bounds indexing during sliding window reads
    padded = [bitstream, zeros(1, maxLen, 'uint32')];
    
    % Pre-allocate output array for reconstructed symbols
    values = zeros(numSymbols, 1);
    
    % Initialize bitstream reading position tracker (1-based index)
    pos = uint32(1);
    
    % Initialize symbol counter variable
    n = 1;
    
    % Precompute an initial window using bitshift instead of multiply
    % Initialize 32-bit uint register to hold current sliding bit window integer
    window = uint32(0);
    
    % Load the first 'maxLen' bits into the sliding window integer
    for k = 1:maxLen
        % Shift current bits left by 1 position and append next bit value from bitstream
        window = bitshift(window, 1) + padded(k);
    % End precompute loop
    end
    
    % Set bitstream index pointer to point to the bit directly following the initial window
    nextBit = maxLen + 1;
    
    % Loop until the requested number of symbols ('numSymbols') have been fully decoded
    while n <= numSymbols
        % Calculate 1-based table index from current sliding window integer value
        idx = window + 1;
        
        % Look up decoded symbol value from precomputed lookup table
        sym = table(idx);
        
        % Look up corresponding bit length for decoded symbol from length table
        len = lenTable(idx);
        
        % Store decoded symbol into output array
        values(n) = sym;
        
        % Slide the window forward by 'len' bits using bit ops
        % Advance window forward bit-by-bit by the exact length of decoded symbol
        for k = 1:len
            % Default new bit value to 0
            newBit = uint32(0);
            
            % Check if next bit index stays within valid padded bitstream boundary
            if nextBit <= numel(padded)
                % Fetch next bit from padded bitstream array
                newBit = padded(nextBit);
            % End boundary check
            end
            
            % Shift window left, append new bit, and mask out high bits beyond maxLen using bitwise AND
            window = bitand(bitshift(window,1) + newBit, uint32(2^maxLen - 1));
            
            % Increment bitstream reading pointer index
            nextBit = nextBit + 1;
        % End window sliding loop
        end
        
        % Increment symbol count tracker
        n = n + 1;
    % End main decoding loop
    end
% End function definition
end
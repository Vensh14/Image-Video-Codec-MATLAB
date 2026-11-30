% Function definition: rapidly encodes a vector of symbols into a binary bitstream using a Huffman dictionary
function bitstream = fast_huffman_encode(values, dict)

    % Check if the dictionary consists of only a single unique symbol with no binary code assigned
    if size(dict,1) == 1 && isempty(dict{1,2})
        % Return an empty array because zero bits are required to represent a single invariant symbol
        bitstream = [];   % single symbol — no bits needed to encode anything
        % Early exit from function for single-symbol dictionary
        return;
    % End conditional check for single-symbol dictionary
    end
    
    % Extract all unique symbol values from the first column of the dictionary cell array into a numeric vector
    symbols = cell2mat(dict(:,1));
    
    % Extract cell array of binary code vectors from the second column of the dictionary
    codes = dict(:,2);
    
    % Find the lookup index location in 'symbols' for every input value in 'values' vector
    [~, idx] = ismember(values, symbols);
    
    % Vectorially retrieve matching binary code cell arrays corresponding to all input values
    matchedCodes = codes(idx);
    
    % Concatenate all individual cell binary vectors into a single 1D numerical bitstream
    bitstream = [matchedCodes{:}];
    
% End function definition
end
% Function definition: performs Run-Length Encoding (RLE) on a 1D vector, returning pairs of [Value, Count]
function encoded = rle_encode(vector)
    % RLE encoding: output format [Value Count]
    
    % Check if input vector is empty
    if isempty(vector)
        % Return empty array if input vector contains no elements
        encoded = [];
        % Early return from function
        return;
    % End empty vector check
    end
    
    % Convert input matrix/vector into a 1D row vector shape
    vector = vector(:)';
    
    % Find positions where value changes: flag true at index 1 and wherever adjacent values differ
    change_idx = [true, vector(1:end-1) ~= vector(2:end)];
    
    % Get numeric indices of starting positions of each uniform value run
    idx = find(change_idx);
    
    % Calculate run lengths (counts) by taking differences between consecutive starting indices
    counts = diff([idx, length(vector)+1]);
    
    % Extract the distinct symbol value at each run start index
    values = vector(idx);
    
    % Output array formatted as two columns: column 1 = values, column 2 = run length counts
    encoded = [values(:), counts(:)];
% End function definition
end


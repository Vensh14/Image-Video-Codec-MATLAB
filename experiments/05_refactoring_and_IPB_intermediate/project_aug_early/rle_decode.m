% Function definition: performs Run-Length Decoding (RLD) on pairs of [Value, Count] to restore original vector
function decoded = rle_decode(encoded)

    % Check if input RLE array is empty
    if isempty(encoded)
        % Return empty array if input contains no encoded data
        decoded = [];
        % Early return from function
        return;
    % End empty encoded array check
    end
    
    % Extract original symbol values from first column of RLE matrix
    values = encoded(:,1);
    
    % Extract run length repetition counts from second column of RLE matrix
    counts = encoded(:,2);
    
    % Reconstruct original vector by repeating each value according to its matching count
    decoded = repelem(values, counts);
    
    % Convert reconstructed array into a 1D column vector shape
    decoded = decoded(:);
    
% End function definition
end
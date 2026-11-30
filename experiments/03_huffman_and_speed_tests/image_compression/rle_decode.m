%{
function vector = rle_decode(rle)

    vector = [];

    for i = 1:size(rle,1)

        zero_count = rle(i,1);
        value = rle(i,2);

        % Add zeros
        vector = [vector zeros(1,zero_count)];

        % Add value
        vector = [vector value];

    end

    % Make sure output is 64 elements
    vector = [vector zeros(1,64-length(vector))];

end
%}

function decoded = rle_decode(encoded)
    % RLE_DECODE Restores the flat RLE array back to the original 1D vector
    if isempty(encoded)
        decoded = []; 
        return; 
    end
    
    values = encoded(1:2:end);
    counts = encoded(2:2:end);
    
    % Reconstruct the sequence using MATLAB's built-in repeating function
    decoded = repelem(values, counts);
end
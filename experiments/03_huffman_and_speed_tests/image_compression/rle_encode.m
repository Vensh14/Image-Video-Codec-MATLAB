%{
function rle = rle_encode(vector)

    rle = [];
    count = 0;

    for i = 1:length(vector)

        if vector(i) == 0
            count = count + 1;

        else
            rle = [rle; count vector(i)];
            count = 0;
        end

    end

    % Store remaining zeros
    if count > 0
        rle = [rle; count 0];
    end

end
%}

function encoded = rle_encode(vector)
    % RLE_ENCODE Compresses a 1D vector into flat [Value1, Count1, Value2, Count2...]
    if isempty(vector)
        encoded = []; 
        return; 
    end
    
    % Force vector to row shape
    vector = vector(:)'; 
    
    % Track changes in elements
    change_idx = [true, vector(1:end-1) ~= vector(2:end)];
    idx = find(change_idx);
    
    % Calculate counts and grab values
    counts = diff([idx, length(vector) + 1]);
    values = vector(idx);
    
    % Interleave values and counts into a 1D vector
    encoded = zeros(1, 2 * length(values));
    encoded(1:2:end) = values;
    encoded(2:2:end) = counts;
end


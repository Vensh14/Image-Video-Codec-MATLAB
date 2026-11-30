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
    % RLE encoding: output format [Value Count]

    if isempty(vector)
        encoded = [];
        return;
    end

    % Convert to row vector
    vector = vector(:)';

    % Find positions where value changes
    change_idx = [true, vector(1:end-1) ~= vector(2:end)];

    idx = find(change_idx);

    % Calculate run lengths
    counts = diff([idx, length(vector)+1]);

    % Extract values
    values = vector(idx);

    % Output as [Value Count]
    encoded = [values(:), counts(:)];

end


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

    if isempty(encoded)
        decoded = [];
        return;
    end

    % For [Value Count] format
    values = encoded(:,1);
    counts = encoded(:,2);

    % Reconstruct original vector
    decoded = repelem(values, counts);

    % Convert to column vector
    decoded = decoded(:);

end
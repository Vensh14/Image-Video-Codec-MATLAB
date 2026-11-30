function [table, lenTable, maxLen] = build_huffman_table(dict)
    if size(dict,1) == 1 && isempty(dict{1,2})
        table = dict{1,1};   % just the single symbol value itself
        lenTable = 0;
        maxLen = 0;           % maxLen = 0 signals "trivial case" to the decoder
        return;
    end

    symbols = cell2mat(dict(:,1));
    codes = dict(:,2);
    lens = cellfun(@length, codes);
    maxLen = max(lens);
    tableSize = 2^maxLen;
    table = zeros(tableSize, 1);
    lenTable = zeros(tableSize, 1);
    for i = 1:numel(symbols)
        code = codes{i};
        len = lens(i);
        padBits = maxLen - len;
        base = bin2dec(char(code + '0')) * 2^padBits;
        idxRange = (base+1):(base + 2^padBits);
        table(idxRange) = symbols(i);
        lenTable(idxRange) = len;
    end
end
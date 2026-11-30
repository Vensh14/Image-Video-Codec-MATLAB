function bitstream = fast_huffman_encode(values, dict)
    if size(dict,1) == 1 && isempty(dict{1,2})
        bitstream = [];   % single symbol — no bits needed to encode anything
        return;
    end
    symbols = cell2mat(dict(:,1));
    codes = dict(:,2);
    [~, idx] = ismember(values, symbols);
    matchedCodes = codes(idx);
    bitstream = [matchedCodes{:}];
end
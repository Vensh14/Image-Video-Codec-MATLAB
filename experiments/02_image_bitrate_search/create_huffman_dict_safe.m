function dict = create_huffman_dict_safe(unique_symbols, probabilities)
    if isscalar(unique_symbols)
        % Only one symbol present — huffmandict can't build a tree for this.
        % Store the symbol with an empty code as a marker meaning "no bits needed."
        dict = {unique_symbols(1), []};
    else
        dict = huffmandict(unique_symbols, probabilities);
    end
end
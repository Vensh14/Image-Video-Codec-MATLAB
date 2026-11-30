% Function definition: builds a Huffman dictionary safely, handling single-symbol edge cases
function dict = create_huffman_dict_safe(unique_symbols, probabilities)

    % Check if the input contains only one single unique symbol
    if isscalar(unique_symbols)
        % Only one symbol present — huffmandict can't build a tree for this.
        % Store the symbol with an empty code as a marker meaning "no bits needed."
        
        % Construct cell array storing the single symbol and an empty matrix [] as its code
        dict = {unique_symbols(1), []};
        
    else
        % If multiple unique symbols exist, proceed with standard Huffman dictionary generation
        
        % Call MATLAB's built-in Huffman dictionary function passing symbols and probability distribution
        dict = huffmandict(unique_symbols, probabilities);
        
    % End conditional check
    end
    
% End function definition
end
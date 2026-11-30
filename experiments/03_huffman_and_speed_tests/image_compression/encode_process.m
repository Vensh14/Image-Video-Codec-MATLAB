function [encoded_data, dict] = encode_process(block, Q)

%function [encoded_count, encoded_value, dict_count, dict_value] = encode_process(block, Q)

    % Convert block to double for calculations
    block = double(block);

    % Shift pixel values from [0,255] to [-128,127]
    block = block - 128;

    % Apply 2-D DCT
    dct_Block = dct2(block);

    % Quantization
    quantized_Block = round(dct_Block ./ Q);

    % Zigzag scan
    zigzag_vector = zigzag(quantized_Block);

    %% 2. Run-Length Encoding (Forward)
    % Compresses the 64 elements into flat [Value, Count, Value, Count...] pairs
    rle_encoded = rle_encode(zigzag_vector);

    %% 3. Prebuilt Huffman Encoding
    % Find unique symbols in the RLE data and calculate their probabilities
    unique_symbols = unique(rle_encoded);
    counts = histcounts(rle_encoded, [unique_symbols, max(unique_symbols)+1]);
    probabilities = counts / length(rle_encoded);

    % Generate the Huffman Dictionary using prebuilt function
    dict = huffmandict(unique_symbols, probabilities);

    % Encode the RLE data into a binary stream using prebuilt function
    encoded_data = huffmanenco(rle_encoded, dict);

    


    
    %{
    % Run-Length Encoding (custom function)
    rle_data = rle_encode(zigzag_vector);

    % Convert RLE matrix to vector
    rle_vector = rle_data(:)';
    disp(rle_vector);

    % Create Huffman dictionary
    symbols = unique(rle_vector);

    % Calculate probability of each symbol
    prob = zeros(size(symbols));

    for i = 1:length(symbols)
        prob(i) = sum(rle_vector == symbols(i));
    end

    prob = prob / length(rle_vector);

    % Create Huffman dictionary
    dict = huffmandict(symbols, prob);

    % Huffman Encoding (MATLAB built-in)
    encoded_data = huffmanenco(rle_vector, dict);
    %}




    %{
    % Separate RLE data
    count_vector = rle_data(:,1);   % zero counts
    value_vector = rle_data(:,2);   % DCT values

    %% Huffman for count

    symbols_count = unique(count_vector);

    prob_count = zeros(size(symbols_count));

    for i = 1:length(symbols_count)
        prob_count(i) = sum(count_vector == symbols_count(i));
    end

    prob_count = prob_count / sum(prob_count);

    dict_count = huffmandict(symbols_count, prob_count);

    encoded_count = huffmanenco(count_vector, dict_count);
    
    %% Huffman for value

    symbols_value = unique(value_vector);

    prob_value = zeros(size(symbols_value));

    for i = 1:length(symbols_value)
        prob_value(i) = sum(value_vector == symbols_value(i));
    end

    prob_value = prob_value / sum(prob_value);

    dict_value = huffmandict(symbols_value, prob_value);

    encoded_value = huffmanenco(value_vector, dict_value);
    %}


    


    
end
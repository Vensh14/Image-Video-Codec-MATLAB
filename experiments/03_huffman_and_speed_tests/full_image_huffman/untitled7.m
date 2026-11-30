% Load your compressed data first if it's not already in the workspace
load('compressedImage.mat');

% Build example inputs using your REAL variables
exampleBitstream   = uint32(compressedData.Y(1:100));      % sample of your actual encoded stream
exampleTable       = uint16(table_Y);                       % from build_huffman_table
exampleLenTable    = uint8(lenTable_Y);                     % from build_huffman_table
exampleMaxLen      = uint8(maxLen_Y);                        % from build_huffman_table
exampleNumSymbols  = uint32(numel(compressedData.count_Y));  % actual symbol count
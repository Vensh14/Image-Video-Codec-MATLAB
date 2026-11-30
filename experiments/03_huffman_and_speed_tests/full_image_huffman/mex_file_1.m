%% Step A: Load your real compressed data
load('compressedImage.mat');

% sanity check — this should print without error
disp(class(compressedData.Y))
disp(numel(compressedData.Y))

%% Step B: Build the Huffman lookup table from your real dictionary
[table_Y, lenTable_Y, maxLen_Y] = build_huffman_table(compressedData.dict_Y);

% sanity check
disp(size(table_Y))
disp(maxLen_Y)

%% Step C: Confirm the normal (non-compiled) function works first
numSym = numel(compressedData.count_Y);
testOutput = fast_huffman_decode(compressedData.Y, table_Y, lenTable_Y, maxLen_Y, numSym);
disp('Normal function ran successfully, size of output:')
disp(size(testOutput))

%% Step D: Build example inputs for codegen (safe length, won't exceed data)
sampleLen = min(100, numel(compressedData.Y));
exampleBitstream  = uint32(compressedData.Y(1:sampleLen));
exampleTable      = uint16(table_Y);
exampleLenTable   = uint8(lenTable_Y);
exampleMaxLen     = uint8(maxLen_Y);
exampleNumSymbols = uint32(numSym);

%% Step E: Compile it
codegen fast_huffman_decode -args {exampleBitstream, exampleTable, exampleLenTable, exampleMaxLen, exampleNumSymbols}
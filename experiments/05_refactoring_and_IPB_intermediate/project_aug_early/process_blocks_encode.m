% Helper Function: Iterates over 8x8 blocks of a spatial/residual channel to perform DCT, quantization, zigzag, and RLE
function [all_rle, rle_lengths] = process_blocks_encode(channelMat, Q, T, isResidual)
    % Set default argument: if isResidual is omitted or empty, default to false (Image/I-frame mode)
    if nargin < 4 || isempty(isResidual)
        isResidual = false;
    end

    % Retrieve row and column dimensions of input spatial matrix
    [rows, cols] = size(channelMat);
    % Calculate total number of 8x8 blocks in this channel
    numBlocks = (rows / 8) * (cols / 8);
    
    % Pre-allocate cell array to store block RLE matrices
    rle_blocks = cell(numBlocks, 1);
    % Pre-allocate vector to store number of RLE pairs per block
    rle_lengths = zeros(numBlocks, 1);
    % Initialize linear block index tracker
    blockIndex = 1;
    
    % Loop vertically through channel in 8-pixel strides
    for row = 1:8:rows
        % Loop horizontally through channel in 8-pixel strides
        for col = 1:8:cols
            % Extract current 8x8 spatial pixel or residual block
            block = channelMat(row:row+7, col:col+7);
            
            % Execute DCT, quantization, zigzag scan, and RLE encoding on block
            rle = encode_block(block, Q, T, isResidual);
            
            % Store block RLE matrix into cell array
            rle_blocks{blockIndex} = rle;
            % Record number of RLE pairs generated for this block
            rle_lengths(blockIndex) = size(rle, 1);
            
            % Increment block index tracker
            blockIndex = blockIndex + 1;
        end
    end
    % Concatenate all individual block RLE matrices vertically into one matrix
    all_rle = vertcat(rle_blocks{:});
end
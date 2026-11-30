% Helper Function: Iterates over 8x8 blocks of a channel to run reverse RLE, dequantization, and IDCT
function spatialChannel = process_blocks_decode(rlePairs, rleLengths, channelSize, Q, T, isResidual)
    % Set default argument: if isResidual is omitted or empty, default to false (Image/I-frame mode)
    if nargin < 6 || isempty(isResidual)
        isResidual = false;
    end

    % Pre-allocate spatial matrix based on mode (uint8 for images/I-frames, double for residuals)
    if isResidual
        spatialChannel = zeros(channelSize);
    else
        spatialChannel = zeros(channelSize, 'uint8');
    end

    % Initialize linear indexing pointer for RLE pairs array
    idxRLE = 1;
    % Initialize block sequence index counter
    blockIndex = 1;
    
    % Loop vertically through channel in 8-pixel strides
    for row = 1:8:channelSize(1)
        % Loop horizontally through channel in 8-pixel strides
        for col = 1:8:channelSize(2)
            % Retrieve total RLE pair count for current 8x8 block
            nBlock = rleLengths(blockIndex);
            
            % Execute reverse RLE, reverse zigzag, dequantization, and IDCT on block
            decodedBlock = decode_block(rlePairs(idxRLE : idxRLE + nBlock - 1, :), Q, T, isResidual);
            
            % Place reconstructed 8x8 block into spatial channel array
            spatialChannel(row:row+7, col:col+7) = decodedBlock;
            
            % Advance linear RLE pointer by block pair length
            idxRLE = idxRLE + nBlock;
            % Increment block counter
            blockIndex = blockIndex + 1;
        end
    end
end
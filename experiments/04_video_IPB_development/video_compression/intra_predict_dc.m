function predictedBlock = intra_predict_dc(reconstructedSoFar, row, col, blockSize)
% INTRA_PREDICT_DC predicts an 8x8 (or blockSize x blockSize) block using
% the average of the row above and column to the left (DC prediction).
% Falls back to 128 (neutral gray) if no neighbor is available (frame edges).
%
% Inputs:
%   reconstructedSoFar - the frame's pixels reconstructed SO FAR
%                         (only blocks before this one in raster order are valid)
%   row, col            - top-left position of the block to predict
%   blockSize           - size of the block (8 for your DCT blocks)
%
% Output:
%   predictedBlock - blockSize x blockSize block, every pixel = predicted DC value

    hasTop  = (row > 1);
    % Is there a block directly above this one?

    hasLeft = (col > 1);
    % Is there a block directly to the left of this one?

    if hasTop
        topRow = reconstructedSoFar(row-1, col:col+blockSize-1);
        % Grab the row of pixels immediately above this block
    else
        topRow = [];
        % No row above - top edge of frame
    end

    if hasLeft
        leftCol = reconstructedSoFar(row:row+blockSize-1, col-1);
        % Grab the column of pixels immediately to the left of this block
    else
        leftCol = [];
        % No column to the left - left edge of frame
    end

    neighborPixels = [topRow(:); leftCol(:)];
    % Combine both into one list of available neighbor pixels

    if isempty(neighborPixels)
        dcValue = 128;
        % No neighbors at all (top-left corner block) - use neutral gray
    else
        dcValue = mean(double(neighborPixels));
        % Average all available neighbor pixels - this is the DC prediction
    end

    predictedBlock = ones(blockSize, blockSize) * dcValue;
    % Fill the whole block with this single predicted value
end
% Function definition: predicts a block using DC intra-prediction (average of top and left reconstructed neighboring pixels)
function predictedBlock = intra_predict(reconstructedSoFar, row, col, blockSize)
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

    % Determine if the current block has a valid neighboring block above it (not top edge of frame)
    hasTop  = (row > 1);
    % Is there a block directly above this one?
    
    % Determine if the current block has a valid neighboring block to its left (not left edge of frame)
    hasLeft = (col > 1);
    % Is there a block directly to the left of this one?
    
    % Extract pixels from the row immediately above the current block if top boundary exists
    if hasTop
        % Slice the 1xblockSize boundary row from the reconstructed frame matrix above the current block
        topRow = reconstructedSoFar(row-1, col:col+blockSize-1);
        % Grab the row of pixels immediately above this block
    else
        % Set top row to empty vector if top boundary does not exist
        topRow = [];
        % No row above - top edge of frame
    end
    
    % Extract pixels from the column immediately left of the current block if left boundary exists
    if hasLeft
        % Slice the blockSizex1 boundary column from the reconstructed frame matrix left of the current block
        leftCol = reconstructedSoFar(row:row+blockSize-1, col-1);
        % Grab the column of pixels immediately to the left of this block
    else
        % Set left column to empty vector if left boundary does not exist
        leftCol = [];
        % No column to the left - left edge of frame
    end
    
    % Flatten top row and left column boundaries into a single 1D column vector of available adjacent pixels
    neighborPixels = [topRow(:); leftCol(:)];
    % Combine both into one list of available neighbor pixels
    
    % Evaluate available boundary pixels to calculate the predicted DC scalar value
    if isempty(neighborPixels)
        % Default DC prediction to neutral gray value (128) when no spatial neighbors are available
        dcValue = 128;
        % No neighbors at all (top-left corner block) - use neutral gray
    else
        % Calculate the arithmetic mean of all available top and left boundary pixel values
        dcValue = mean(double(neighborPixels));
        % Average all available neighbor pixels - this is the DC prediction
    end
    
    % Generate a blockSize x blockSize spatial prediction matrix populated entirely with the calculated DC scalar value
    predictedBlock = ones(blockSize, blockSize) * dcValue;
    % Fill the whole block with this single predicted value

% End function definition
end
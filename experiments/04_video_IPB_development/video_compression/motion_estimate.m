function [bestDx, bestDy] = motion_estimate(currentBlock, prevFrame, row, col, blockSize, searchRange)
% MOTION_ESTIMATE finds the best matching block in the previous frame
% for a given block in the current frame, by trying small pixel shifts
% and picking whichever shift makes the blocks look most alike.
%
% Inputs:
%   currentBlock  - the block from the CURRENT frame we want to match
%   prevFrame     - the full PREVIOUS (reconstructed) frame to search in
%   row, col      - top-left position of currentBlock in the current frame
%   blockSize     - size of the block (e.g. 16 for a 16x16 macroblock)
%   searchRange   - how far (in pixels) to search around (row, col)
%
% Outputs:
%   bestDx, bestDy - the pixel shift that gave the best match (motion vector)

    [frameRows, frameCols] = size(prevFrame);
    % Get the previous frame's height and width, so we can check we
    % don't search outside the image boundaries later.

    minSAD = inf;
    % Keeps track of the smallest "difference score" found so far.
    % Start at infinity so that the very first comparison always wins.

    bestDx = 0;
    bestDy = 0;
    % Default motion vector = no movement, in case nothing better is found
    % (e.g. if the whole search range falls outside the frame).

    for dy = -searchRange:searchRange
        % Try every vertical shift from -searchRange to +searchRange.
        % Example: searchRange = 8 means dy goes from -8 to +8.

        for dx = -searchRange:searchRange
            % Try every horizontal shift too, for each dy above.
            % Together, dx and dy cover every position in a square
            % search window around the original (row, col).

            refRow = row + dy;
            refCol = col + dx;
            % Compute the actual pixel position in the previous frame
            % that this (dx, dy) shift points to.

            if refRow < 1 || refCol < 1 || ...
               (refRow + blockSize - 1) > frameRows || ...
               (refCol + blockSize - 1) > frameCols
                continue;
                % Skip this shift if the block would go outside the
                % frame (e.g. negative index, or past the last row/col).
                % 'continue' jumps to the next dx/dy without crashing.
            end

            candidateBlock = prevFrame(refRow:refRow+blockSize-1, refCol:refCol+blockSize-1);
            % Cut out the block from the previous frame at this shifted
            % position — this is the "candidate" we're comparing against.

            SAD = sum(abs(double(currentBlock(:)) - double(candidateBlock(:))));
            % Sum of Absolute Differences (SAD):
            % - subtract every matching pixel pair
            % - take the absolute value (so + and - differences don't cancel out)
            % - add them all up into one number
            % Lower SAD = the two blocks look more alike.
            % (:) flattens the block into a column so subtraction works
            % element-by-element regardless of the 2D shape.

            if SAD < minSAD
                % If this candidate is a better match than anything seen
                % so far, remember it.
                minSAD = SAD;
                bestDx = dx;
                bestDy = dy;
            end

        end
    end
    % After checking every dx, dy combination in the search window,
    % bestDx/bestDy hold the shift that produced the smallest SAD —
    % i.e. the best-matching block found in the previous frame.
end
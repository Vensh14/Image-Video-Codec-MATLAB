function [bestDx, bestDy] = motion_estimate_three_step(currentBlock, prevFrame, row, col, blockSize, searchRange)
% MOTION_ESTIMATE_THREE_STEP finds a good matching block using
% Three-Step Search instead of checking every position (full search).
% Same inputs/outputs as motion_estimate.m - can be swapped in directly.

    [frameRows, frameCols] = size(prevFrame);
    % Get previous frame size, to check search stays inside the frame

    centerDx = 0;
    centerDy = 0;
    % Start the search at no movement (0,0) - the original block position

    step = max(1, floor(searchRange / 2));
    % Start with a large step size (about half the search range)
    % Example: searchRange = 8 -> step starts at 4

    minSAD = inf;
    % Track the best (lowest) difference score found so far

    while step >= 1
        % Keep searching with shrinking step sizes until step reaches 1

        bestLocalDx = centerDx;
        bestLocalDy = centerDy;
        % Assume center is best for now, may get overwritten below

        for dy = -step:step:step
            % Only check -step, 0, +step (not every value) - 3 vertical options
            for dx = -step:step:step
                % Same for horizontal - 3 horizontal options
                % Together this checks a 3x3 grid = 9 points (including center)

                testDx = centerDx + dx;
                testDy = centerDy + dy;
                % Candidate shift = current center + this grid offset

                refRow = row + testDy;
                refCol = col + testDx;
                % Actual pixel position in the previous frame for this candidate

                if refRow < 1 || refCol < 1 || ...
                   (refRow + blockSize - 1) > frameRows || ...
                   (refCol + blockSize - 1) > frameCols
                    continue;
                    % Skip candidates that would go outside the frame
                end

                candidateBlock = prevFrame(refRow:refRow+blockSize-1, refCol:refCol+blockSize-1);
                % Grab the candidate block from the previous frame

                SAD = sum(abs(double(currentBlock(:)) - double(candidateBlock(:))));
                % Same difference score as full search (Sum of Absolute Differences)

                if SAD < minSAD
                    % Found a better match than anything seen so far
                    minSAD = SAD;
                    bestLocalDx = testDx;
                    bestLocalDy = testDy;
                end
            end
        end

        centerDx = bestLocalDx;
        centerDy = bestLocalDy;
        % Move the search center to wherever the best match in this round was

        step = floor(step / 2);
        % Shrink the step size for the next round (search gets finer)
    end

    bestDx = centerDx;
    bestDy = centerDy;
    % Final result after all rounds - this is the motion vector
end
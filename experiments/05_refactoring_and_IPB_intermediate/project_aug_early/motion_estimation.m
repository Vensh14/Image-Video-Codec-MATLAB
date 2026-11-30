% Function definition: computes motion vectors using the Three-Step Search (TSS) block matching algorithm
function [bestDx, bestDy] = motion_estimation(currentBlock, prevFrame, row, col, blockSize, searchRange)
% MOTION_ESTIMATE_THREE_STEP finds a good matching block using
% Three-Step Search instead of checking every position (full search).
% Same inputs/outputs as motion_estimate.m - can be swapped in directly.

    % Retrieve height and width of reference frame to enforce boundary limits
    [frameRows, frameCols] = size(prevFrame);
    % Get previous frame size, to check search stays inside the frame
    
    % Initialize search center horizontal displacement component to 0
    centerDx = 0;
    % Initialize search center vertical displacement component to 0
    centerDy = 0;
    % Start the search at no movement (0,0) - the original block position
    
    % Compute initial search step size as half the search parameter range (clamped to minimum step size 1)
    step = max(1, floor(searchRange / 2));
    % Start with a large step size (about half the search range)
    % Example: searchRange = 8 -> step starts at 4
    
    % Set initial minimum Sum of Absolute Differences (SAD) value to infinity
    minSAD = inf;
    % Track the best (lowest) difference score found so far
    
    % Continue search iteration rounds until step size shrinks below 1
    while step >= 1
        % Keep searching with shrinking step sizes until step reaches 1
        
        % Initialize local round best horizontal displacement with current center displacement
        bestLocalDx = centerDx;
        % Initialize local round best vertical displacement with current center displacement
        bestLocalDy = centerDy;
        % Assume center is best for now, may get overwritten below
        
        % Iterate through vertical offsets in three discrete steps: -step, 0, +step
        for dy = -step:step:step
            % Only check -step, 0, +step (not every value) - 3 vertical options
            
            % Iterate through horizontal offsets in three discrete steps: -step, 0, +step
            for dx = -step:step:step
                % Same for horizontal - 3 horizontal options
                % Together this checks a 3x3 grid = 9 points (including center)
                
                % Compute total candidate horizontal shift relative to original block coordinate
                testDx = centerDx + dx;
                % Compute total candidate vertical shift relative to original block coordinate
                testDy = centerDy + dy;
                % Candidate shift = current center + this grid offset
                
                % Calculate top candidate row index in previous reference frame
                refRow = row + testDy;
                % Calculate left candidate column index in previous reference frame
                refCol = col + testDx;
                % Actual pixel position in the previous frame for this candidate
                
                % Verify if candidate block boundaries exceed reference frame dimensions
                if refRow < 1 || refCol < 1 || ...
                   (refRow + blockSize - 1) > frameRows || ...
                   (refCol + blockSize - 1) > frameCols
                    
                    % Skip evaluation for candidate blocks positioned outside frame boundary
                    continue;
                    % Skip candidates that would go outside the frame
                end
                
                % Slice candidate reference block matching the current spatial dimensions
                candidateBlock = prevFrame(refRow:refRow+blockSize-1, refCol:refCol+blockSize-1);
                % Grab the candidate block from the previous frame
                
                % Compute Sum of Absolute Differences (SAD) error metric between current and candidate block
                SAD = sum(abs(double(currentBlock(:)) - double(candidateBlock(:))));
                % Same difference score as full search (Sum of Absolute Differences)
                
                % Compare candidate SAD against best recorded minimum SAD score
                if SAD < minSAD
                    % Update global minimum SAD score with current candidate SAD
                    minSAD = SAD;
                    % Record candidate horizontal displacement as new local best
                    bestLocalDx = testDx;
                    % Record candidate vertical displacement as new local best
                    bestLocalDy = testDy;
                end
            % End horizontal step loop
            end
        % End vertical step loop
        end
        
        % Shift search pattern center horizontal displacement to local best position
        centerDx = bestLocalDx;
        % Shift search pattern center vertical displacement to local best position
        centerDy = bestLocalDy;
        % Move the search center to wherever the best match in this round was
        
        % Halve step size parameter for next search refinement round
        step = floor(step / 2);
        % Shrink the step size for the next round (search gets finer)
    % End while search loop
    end
    
    % Return final optimal horizontal motion vector component
    bestDx = centerDx;
    % Return final optimal vertical motion vector component
    bestDy = centerDy;
    % Final result after all rounds - this is the motion vector

% End function definition
end
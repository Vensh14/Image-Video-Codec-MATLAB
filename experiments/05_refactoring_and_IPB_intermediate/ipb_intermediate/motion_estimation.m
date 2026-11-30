function [bestDx, bestDy] = motion_estimation(currentBlock, prevFrame, row, col, blockSize, searchRange)
    % bestDx, bestDy are motion vectors (output)
    % currentblock (block from current frame), prevFrame (Previous/
    % Reference frame), row-col: position, blocksize (16x16), 
    % Searchrange: distance to search matching block

    % Get previous frame size
    [frameRows, frameCols] = size(prevFrame);   % use to prevent search from going outside of the frame

    % Start from no movement position (Initial position)
    centerDx = 0;
    centerDy = 0;

    % Set initial search step size
    step = max(1, floor(searchRange / 2));

    % Store the smallest SAD value found
    minSAD = inf;

    %fprintf('Block position : row = %d, col = %d\n', row, col);
    %fprintf('Block size     : %d x %d\n', blockSize, blockSize);
    %fprintf('Search range   : %d\n', searchRange);

    % Continue searching until step becomes 1
    while step >= 1

        %{
        fprintf('\n----------------------------------------\n');
        fprintf('STEP = %d\n', step);
        fprintf('Search center = (Dx = %d, Dy = %d)\n', ...
            centerDx, centerDy);
        fprintf('----------------------------------------\n');
        %}

        % Assume current center position is the best
        bestLocalDx = centerDx;
        bestLocalDy = centerDy;

        % Check 9 nearby positions around current center
        for dy = -step:step:step
            for dx = -step:step:step

                % Calculate new motion position
                testDx = centerDx + dx;
                testDy = centerDy + dy;

                % Calculate corresponding position in previous frame
                refRow = row + testDy;
                refCol = col + testDx;

                % Ignore positions outside the frame
                if refRow < 1 || refCol < 1 || ...
                   (refRow + blockSize - 1) > frameRows || ...
                   (refCol + blockSize - 1) > frameCols
                    continue;
                end

                % Get candidate block from previous frame
                candidateBlock = prevFrame(refRow:refRow+blockSize-1, ...
                                           refCol:refCol+blockSize-1);

                % Calculate difference between current and candidate block
                SAD = sum(abs(double(currentBlock(:)) - double(candidateBlock(:))));

                %{
                % Display result
                fprintf('Dx=%3d Dy=%3d | Ref=(%3d,%3d) | SAD=%8.0f', ...
                    testDx, testDy, refRow, refCol, SAD);
                %}
        
                % Update best position if this match is better
                if SAD < minSAD
                    minSAD = SAD;
                    bestLocalDx = testDx;
                    bestLocalDy = testDy;
                end
            end
        end

        % Move search center to the best location found
        centerDx = bestLocalDx;
        centerDy = bestLocalDy;
    
        %{
        fprintf('\nBest result for step %d:\n', step);
        fprintf('    Dx  = %d\n', centerDx);
        fprintf('    Dy  = %d\n', centerDy);
        fprintf('    SAD = %.0f\n', minSAD);
        %}
        
        % Reduce step size for finer search
        step = floor(step / 2);
    end

    % Return final motion vector
    bestDx = centerDx;
    bestDy = centerDy;
end



%{
%%
clc;
clear;

% Create previous frame
prevFrame = zeros(8,8);

% Put a simple 2x2 object in previous frame
prevFrame(3:4,3:4) = 10;

% Create current frame
currentFrame = zeros(8,8);

% Object has moved 2 pixels to the right
currentFrame(3:4,5:6) = 10;

% Extract the current block containing the object
currentBlock = currentFrame(3:6,5:8);

% Parameters
row = 3;
col = 5;
blockSize = 4;
searchRange = 4;

% Run motion estimation
[bestDx, bestDy] = motion_estimation( ...
    currentBlock, prevFrame, row, col, blockSize, searchRange);

fprintf('Best Dx = %d\n', bestDx);
fprintf('Best Dy = %d\n', bestDy);
%}
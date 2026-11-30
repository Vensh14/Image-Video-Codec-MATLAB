% Function definition: converts an 8x8 2D block into a 1D vector following standard JPEG zigzag order
function zigzag_vector = zigzag(matrix)
    % ZIGZAG_SCAN Converts an 8x8 matrix into a 1D vector of 64 elements.
    %
    % MATLAB 1-based, column-major lookup index map:
    
    % Define the 1x64 index lookup table matching MATLAB's column-major indexing for zigzag traversal
    ZIGZAG_MAP = [
         1,  9,  2,  3, 10, 17, 25, 18, ...
        11,  4,  5, 12, 19, 26, 33, 41, ...
        34, 27, 20, 13,  6,  7, 14, 21, ...
        28, 35, 42, 49, 57, 50, 43, 36, ...
        29, 22, 15,  8, 16, 23, 30, 37, ...
        44, 51, 58, 59, 52, 45, 38, 31, ...
        24, 32, 39, 46, 53, 60, 61, 54, ...
        47, 40, 48, 55, 62, 63, 56, 64
    ];
    
    % Ensure input is exactly 8x8
    % Check if input dimensions differ from 8 rows by 8 columns
    if ~isequal(size(matrix), [8, 8])
        % Throw an error if matrix dimension check fails
        error('Input matrix must be of size 8x8.');
    % End size check conditional block
    end
    
    % Map the matrix elements to the 1D vector using the lookup table
    % Reorder matrix elements into a 1D 1x64 array using index mapping
    zigzag_vector = matrix(ZIGZAG_MAP);
% End function definition
end
% =========================================================================
% CLASS: ImageCompression
% PURPOSE: Steps of basic image compression system
%
% AUTHOR: [Venshgar S. / E/21/418]
% =========================================================================

classdef ImageCompression
    properties
        BaseQMatrix_Y  % Luminance matrix
        BaseQMatrix_C  % Chrominance matrix
        ZigzagIndices  % Zigzag scanning index map
    end
    
    methods
        function obj = ImageCompression()
            % Quantization Matrix for Luminance (Y) [Used in standard jpeg format]
            obj.BaseQMatrix_Y = [ ...
                16, 11, 10, 16, 24,  40,  51,  61; ...
                12, 12, 14, 19, 26,  58,  60,  55; ...
                14, 13, 16, 24, 40,  57,  69,  56; ...
                14, 17, 22, 29, 51,  87,  80,  62; ...
                18, 22, 37, 56, 68,  109, 103, 77; ...
                24, 35, 55, 64, 81,  104, 113, 92; ...
                49, 64, 78, 87, 103, 121, 120, 101; ...
                72, 92, 95, 98, 112, 100, 103, 99];
            
            % Quantization Matrix for Chrominance (Cb, Cr)  [Used in standard jpeg format]
            obj.BaseQMatrix_C = [ ...
                17, 18, 24, 47, 99, 99, 99, 99; ...
                18, 21, 26, 66, 99, 99, 99, 99; ...
                24, 26, 56, 99, 99, 99, 99, 99; ...
                47, 66, 99, 99, 99, 99, 99, 99; ...
                99, 99, 99, 99, 99, 99, 99, 99; ...
                99, 99, 99, 99, 99, 99, 99, 99; ...
                99, 99, 99, 99, 99, 99, 99, 99; ...
                99, 99, 99, 99, 99, 99, 99, 99];
            
            % Zigzag scan mapping for an 8x8 matrix (1st column number placed (1-8), second column (9-16),....)
            obj.ZigzagIndices = [ ...
                1,  2,  9,  17, 10, 3,  4,  11, ...
                18, 25, 33, 26, 19, 12, 5,  6,  ...
                13, 20, 27, 34, 41, 49, 42, 35, ...
                28, 21, 14, 7,  8,  15, 22, 29, ...
                36, 43, 50, 57, 58, 49, 44, 37, ...
                30, 23, 16, 24, 31, 38, 45, 52, ...
                59, 60, 53, 46, 39, 32, 40, 47, ...
                54, 61, 62, 55, 48, 56, 63, 64];
        end
        
        function qMatrix = getQMatrix(obj, qualityMode, isChrominance)
            % Select base matrix depending on whether it's Y or Cb/Cr channel
            if isChrominance
                baseMatrix = obj.BaseQMatrix_C;         % Select quantization matrix for crominance matrix
            else
                baseMatrix = obj.BaseQMatrix_Y;         % Select quantization matrix for luminance matrix
            end
            
            % Scaling factor of quantization matrix according to the
            % quality that user need
            % Above given matrces are used as medium quality
            % scaling factors 5, 0.2 used for low, high qualities
            switch lower(qualityMode)
                case 'low'
                    scale = 10.0; % Coarse quantization
                case 'medium'
                    scale = 2.0; % Standard profile
                case 'high'
                    scale = 0.5; % Fine quantization
                otherwise
                    scale = 1.0;
            end
            qMatrix = max(1, min(255, round(baseMatrix .* scale)));
        end
        
        function [paddedImg, origH, origW] = padImage(~, img)
            % Function for pixel padding
            % Original height and width of the input image
            [origH, origW, ~] = size(img);

            % Calculate how many extra rows (padH) and columns (padW) 
            % are needed to make the image dimensions perfectly divisible by 8
            padH = mod(8 - mod(origH, 8), 8);
            padW = mod(8 - mod(origW, 8), 8);

            % Add the padding to the bottom and right sides
            % Uses 'replicate' to copy the outermost border pixels outward,
            % preventing sharp synthetic edges that would hurt compression
            paddedImg = padarray(img, [padH, padW, 0], 'replicate', 'post');
        end
        
        function dctBlock = forwardDct2D(~, block)
            % forward DCT transform (Dicrete Cosine Transform)
            % Level Shift the block by subtracting 128.
            % This converts unsigned 8-bit pixels (0 to 255) into signed values 
            % (-128 to 127), centering the data around zero for better mathematical processing.
            shifted = double(block) - 128.0;
            
            % Apply the 2D Discrete Cosine Transform (2D-DCT).
            % This transforms the spatial pixel values into frequency coefficients,
            % packing the most important visual information into the top-left corner.
            dctBlock = dct2(shifted);
        end
        
        function reconBlock = inverseDct2D(~, dctBlock)
            % inverse DCT
            % Apply the 2D Inverse Discrete Cosine Transform (2D-IDCT).
            % This converts the frequency coefficients back into spatial pixel values.
            recon = idct2(dctBlock);
            
            % Step 2: Reverse the level shift and clamp values.
            % We add 128.0 to shift the values back to the original 0-255 range.
            % The min/max functions (clamping) ensure no values clip below 0 or above 255
            % before converting the data type back to standard image pixels (uint8).
            reconBlock = uint8(max(0, min(255, recon + 128.0)));
        end
        
       function qBlock = quantize(~, dctBlock, qMatrix)
            % Divide every frequency coefficient by its step-size in the 
            % quantization matrix, then round to the nearest whole integer.
            % This discards unnoticeable fine detail to allow compression.
            qBlock = round(dctBlock ./ qMatrix);
        end
        
        function deqBlock = dequantize(~, qBlock, qMatrix)
            % Multiply the quantized integers back by the step-sizes.
            % This restores the general scale of the original frequencies,
            % though the exact precision lost during rounding is gone forever.
            deqBlock = qBlock .* qMatrix;
        end
        
        function vector = zigzagScan(obj, block)
            % Reorder the 8x8 matrix elements into a 64-element 1D vector
            % following a winding zigzag path. This groups all the important
            % numbers at the front and pushes trailing zeros to the end.
            vector = block(obj.ZigzagIndices);
        end
        
        function block = inverseZigzag(obj, vector)
            % Map the 64-element 1D vector back into a standard 8x8 grid.
            % It places each value precisely back into its original frequency position
            % using the exact same winding path layout.
            block = zeros(8, 8);
            block(obj.ZigzagIndices) = vector;
        end
        
        function rleStream = runLengthEncode(~, vector)
            % Find the index of the very last non-zero number in the 64-element vector.
            lastNonZero = find(vector, 1, 'last');
            
            % If the entire vector contains only zeros, return a single EOB [0,0] marker immediately.
            if isempty(lastNonZero)
                rleStream = [0, 0];
                return;
            end
            
            % Initialize an empty matrix for pairs and a counter to track consecutive zeros.
            rleStream = [];
            run = 0;
            
            % Loop through the vector up until the last non-zero element.
            for i = 1:lastNonZero
                if vector(i) == 0
                    % If the element is zero, increment the zero-run counter.
                    run = run + 1;
                else
                    % If non-zero, store the accumulated zero count and the value as a new row.
                    rleStream = [rleStream; run, vector(i)]; %#ok<AGROW>
                    run = 0; % Reset the zero-run counter for the next sequence.
                end
            end
            
            % If there are trailing zeros remaining at the end of the block, append the EOB [0,0] marker.
            if lastNonZero < 64
                rleStream = [rleStream; 0, 0]; 
            end
        end
        
        function vector = runLengthDecode(~, rleStream)
            % Initialize a blank 64-element row vector filled with zeros.
            vector = zeros(1, 64);
            
            % Setup a pointer track index to place non-zero values into the vector.
            idx = 1;
            
            % Loop through each row pair [run, value] inside the compressed RLE stream.
            for i = 1:size(rleStream, 1)
                run = rleStream(i, 1);
                val = rleStream(i, 2);
                
                % If we hit a [0, 0] marker, it represents the End-of-Block (EOB);
                % stop decoding immediately as the remaining vector indices should stay zero.
                if run == 0 && val == 0
                    break;
                end
                
                % Advance the pointer forward by the run count to skip over the compressed zeros.
                idx = idx + run;
                
                % Place the non-zero value at the target index, then shift forward by one slot.
                if idx <= 64
                    vector(idx) = val;
                    idx = idx + 1;
                end
            end
        end
        

        function bitCount = simulateHuffmanSize(~, rleStream)
            % Initialize the bit counter for the current block to zero.
            bitCount = 0;
            
            % Loop through each row pair [run, value] inside the RLE stream.
            for i = 1:size(rleStream, 1)
                val = rleStream(i, 2);
                
                % Add a fixed 4 bits to store the "run" length (handles 0 to 15 zero counts).
                bitCount = bitCount + 4; 
                
                if val ~= 0
                    % Calculate variable bits needed for the value amplitude category size, 
                    % plus an extra bit to specify the sign (positive or negative).
                    bitCount = bitCount + floor(log2(abs(val))) + 1;
                else
                    % Add 2 extra bits to handle the End-of-Block [0,0] marker code configuration.
                    bitCount = bitCount + 2; 
                end
            end
        end
    end
end
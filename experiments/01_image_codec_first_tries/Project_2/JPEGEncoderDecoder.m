classdef JPEGEncoderDecoder < handle
    properties
        Q8 % Standard JPEG Luminance Quantization Matrix
        Q  % Scaled Quantization Matrix based on quality
        ZigzagIndices % 1D linear indices for zigzag scanning
        InverseZigzagIndices % Reverse mapping indices
    end
    
    methods
        function obj = JPEGEncoderDecoder(qualityFactor)
            % Constructor: Initializes matrices and paths
            if nargin < 1
                qualityFactor = 50; % Default quality
            end
            
            % Standard JPEG Luminance Quantization Matrix
            obj.Q8 = [16, 11, 10, 16, 24,  40,  51,  61;
                      12, 12, 14, 19, 26,  58,  60,  55;
                      14, 13, 16, 24, 40,  57,  69,  56;
                      14, 17, 22, 29, 51,  87,  80,  62;
                      18, 22, 37, 56, 68,  109, 103, 77;
                      24, 35, 55, 64, 81,  104, 113, 92;
                      49, 64, 78, 87, 103, 121, 120, 101;
                      72, 92, 95, 98, 112, 100, 103, 99];
                  
            obj.setQuality(qualityFactor);
            obj.generateZigzagIndices();
        end
        
        function setQuality(obj, quality)
            % Scales the quantization matrix based on quality factor (1-100)
            if quality < 1, quality = 1; end
            if quality > 100, quality = 100; end
            
            if quality < 50
                scale = 5000 / quality;
            else
                scale = 200 - 2 * quality;
            end
            
            obj.Q = floor((obj.Q8 * scale + 50) / 100);
            obj.Q(obj.Q == 0) = 1; % Prevent division by zero
        end
        
        function generateZigzagIndices(obj)
            % Generates MATLAB linear indices for an 8x8 matrix zigzag traversal
            indMatrix = reshape(1:64, 8, 8)'; 
            indices = [];
            for k = 1:15
                diagElems = diag(fliplr(indMatrix), k-8);
                if mod(k, 2) == 0
                    diagElems = flipud(diagElems);
                end
                indices = [indices; diagElems];
            end
            obj.ZigzagIndices = indices;
            [~, obj.InverseZigzagIndices] = sort(indices);
        end
        
        % ==========================================
        % FORWARD CORE PROCESSES (Encoding)
        % ==========================================
        
        function shiftedBlock = levelShiftForward(~, block)
            % Validates 8x8 block and shifts unsigned 0-255 to signed -128 to 127
            assert(all(size(block) == [8, 8]), 'Block size must be exactly 8x8.');
            shiftedBlock = double(block) - 128.0;
        end
        
        function dctBlock = forwardDCT(~, block)
            % 2D Discrete Cosine Transform using MATLAB's built-in dct2
            dctBlock = dct2(block);
        end
        
        function qBlock = quantize(obj, dctBlock)
            % Divides by quantization matrix and rounds to nearest integer
            qBlock = round(dctBlock ./ obj.Q);
        end
        
        function zigzagArray = zigzagScan(obj, qBlock)
            % Flattens 8x8 matrix into a 1D column vector of 64 elements via zigzag
            % Transpose is used because MATLAB flattens column-major by default
            transposed = qBlock';
            zigzagArray = transposed(obj.ZigzagIndices);
        end
        
        function rleData = runLengthEncode(~, zigzagArray)
            % [Placeholder] Run-length encoding implementation
            rleData = zigzagArray;
        end
        
        function huffmanData = huffmanEncode(~, rleData)
            % [Placeholder] Huffman encoding implementation
            huffmanData = rleData;
        end
        
        % ==========================================
        % REVERSE CORE PROCESSES (Decoding)
        % ==========================================
        
        function rleData = huffmanDecode(~, huffmanData)
            % [Placeholder] Huffman decoding implementation
            rleData = huffmanData;
        end
        
        function zigzagArray = runLengthDecode(~, rleData)
            % [Placeholder] Run-length decoding implementation
            zigzagArray = rleData;
        end
        
        function qBlock = inverseZigzagScan(obj, zigzagArray)
            % Reconstructs the 8x8 matrix from the 1D array
            transposed = zeros(8, 8);
            transposed(obj.InverseZigzagIndices) = zigzagArray;
            qBlock = transposed';
        end
        
        function dctBlock = dequantize(obj, qBlock)
            % Multiplies by the quantization matrix to restore scale
            dctBlock = double(qBlock) .* obj.Q;
        end
        
        function block = inverseDCT(~, dctBlock)
            % 2D Inverse Discrete Cosine Transform
            block = idct2(dctBlock);
        end
        
        function originalRangeBlock = levelShiftReverse(~, block)
            % Shifts signed -128 to 127 back to unsigned 0-255 and casts to uint8
            originalRangeBlock = block + 128.0;
            originalRangeBlock = uint8(clip(originalRangeBlock, 0, 255));
        end
    end
end

% Helper function for clipping inside the class context
function out = clip(val, low, high)
    out = max(low, min(val, high));
end
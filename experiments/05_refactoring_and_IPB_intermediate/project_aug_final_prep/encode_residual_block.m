function rle_encoded = encode_residual_block(block, Q, T)
% ENCODE_RESIDUAL_BLOCK  Core 8x8 block encoder: DCT -> quantize -> zigzag -> RLE.
%
% This is the CANONICAL encoder used everywhere a block needs to be turned
% into a run-length-encoded stream. It assumes the input is already
% "zero-centered" (i.e. a residual, or a pixel block that has already had
% 128 subtracted from it). encode_process.m wraps this function and adds
% the pixel level-shift step for raw intra 8-bit blocks.
%
%   block : 8x8 numeric block (residual or already level-shifted pixels)
%   Q     : 8x8 quantization matrix (Q_Y or Q_C from quantization_matrix.m)
%   T     : 8x8 DCT transform matrix
%
%   rle_encoded : Nx2 matrix of [value, run-length] pairs

    block = double(block);
    % Ensure floating point math regardless of input class (uint8, int16, etc.)

    dct_Block = T * block * T';
    % 2-D DCT via matrix multiplication: T * block * T' (equivalent to dct2)

    quantized_Block = round(dct_Block ./ Q);
    % Quantize each DCT coefficient by dividing by the matching Q entry and rounding

    zigzag_vector = zigzag(quantized_Block);
    % Flatten the 8x8 quantized block into a 64-element vector in zigzag order
    % (groups low frequencies together, which helps run-length encoding)

    rle_encoded = rle_encode(zigzag_vector);
    % Run-length encode the zigzag vector into [value, count] pairs
end

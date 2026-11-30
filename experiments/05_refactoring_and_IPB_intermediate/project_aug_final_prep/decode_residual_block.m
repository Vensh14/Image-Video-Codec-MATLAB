function reconstructed_block = decode_residual_block(decoded_rle, Q, T)
% DECODE_RESIDUAL_BLOCK  Core 8x8 block decoder: RLE -> zigzag^-1 -> dequantize -> inverse DCT.
%
% This is the CANONICAL decoder used everywhere an RLE stream needs to be
% turned back into an 8x8 block. It returns a plain double residual block
% (NOT shifted back by +128 and NOT rounded/cast to uint8). decode_process.m
% wraps this function and adds the "add 128 back, round, cast to uint8"
% steps needed for a final displayable intra pixel block.
%
%   decoded_rle : Nx2 matrix of [value, run-length] pairs
%   Q           : 8x8 quantization matrix (Q_Y or Q_C)
%   T           : 8x8 DCT transform matrix
%
%   reconstructed_block : 8x8 double residual block

    r_zigzag_vector = rle_decode(decoded_rle);
    % Run-length decode back into the flat 64-element zigzag-ordered vector

    r_quantized_block = reverse_zigzag(r_zigzag_vector);
    % Un-flatten the zigzag vector back into an 8x8 quantized-coefficient block

    r_dct_block = r_quantized_block .* Q;
    % Dequantize: multiply each coefficient back by its quantization step

    reconstructed_block = T' * r_dct_block * T;
    % Inverse 2-D DCT via matrix multiplication: T' * block * T (equivalent to idct2)
end

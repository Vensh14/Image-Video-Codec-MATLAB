function padded = pad_to_multiple(channel, blockSize)
% PAD_TO_MULTIPLE  Replicate-pads a 2D channel (bottom/right only) so both
% dimensions become an exact multiple of blockSize.
%
% REFACTOR NOTE: the expression
%   padarray(X, [mod(N-mod(size(X,1),N),N), mod(N-mod(size(X,2),N),N)], 'replicate', 'post')
% was repeated verbatim (with different N and X each time) more than a
% dozen times across image_compression.m, intra_compression.m,
% compress_p_frame.m and compress_b_frame.m. It is now this one function.
%
%   channel   : 2D matrix (a single Y, Cb, or Cr channel)
%   blockSize : block size the output dimensions must be a multiple of
%
%   padded : channel, replicate-padded on the bottom/right edges only

    rowPad = mod(blockSize - mod(size(channel,1), blockSize), blockSize);
    % Rows needed to reach the next multiple of blockSize (0 if already aligned)

    colPad = mod(blockSize - mod(size(channel,2), blockSize), blockSize);
    % Columns needed to reach the next multiple of blockSize (0 if already aligned)

    padded = padarray(channel, [rowPad, colPad], 'replicate', 'post');
    % Pad only on the bottom/right ('post'), repeating edge pixels ('replicate')
    % so the padding doesn't introduce artificial edges/frequencies
end

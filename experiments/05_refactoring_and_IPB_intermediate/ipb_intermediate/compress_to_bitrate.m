function [bestScale, finalSize, finalPSNR, finalRGB, finalMAE] = ...
    compress_to_bitrate(rgb_Img, targetBits, T)

% Find scale that gives compressed size close to target
bestScale = log_linear_scale_search(rgb_Img, targetBits, T);

% Perform final encoding using selected scale
[finalSize, compressedData] = ...
    image_compression_encode_only(rgb_Img, bestScale, T);

% Decode the final compressed data
[finalRGB, finalPSNR] = ...
    image_compression_decode_only(compressedData, rgb_Img, T);

% Calculate MAE of final reconstructed image
finalMAE = calculate_mae(rgb_Img, finalRGB);

end
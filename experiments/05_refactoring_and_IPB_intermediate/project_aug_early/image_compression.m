% Function definition: performs full encoding and decoding pass, measures size/PSNR, and saves compressed data
function [compressedSize, psnr_val, reconstructedRGB] = image_compression(rgb_Img, scale, T)

    % Step 1: Encode image using encode-only function pipeline (receives total bits and data struct)
    [compressedSize, compressedData] = image_compression_encode_only(rgb_Img, scale, T);

    % Save compressed structure to MAT file on disk
    %save('compressedImage.mat', 'compressedData');

    % Step 2: Decode image using decode-only function pipeline
    [reconstructedRGB, psnr_val] = image_compression_decode_only(compressedData, rgb_Img, T);
end
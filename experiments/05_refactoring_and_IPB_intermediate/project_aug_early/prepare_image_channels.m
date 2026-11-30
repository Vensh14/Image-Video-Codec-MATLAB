% Helper Function: Prepares input RGB image by converting to YCbCr, subsampling chroma, and padding
function [channels, paddedSizes, origRows, origCols] = prepare_image_channels(rgb_Img)
    % Convert input RGB image to YCbCr color space
    ycbcr_Img = rgb2ycbcr(rgb_Img);
    % Store original unpadded spatial dimensions
    [origRows, origCols, ~] = size(ycbcr_Img);
    
    % Split Y, Cb, Cr channels and downsample Cb/Cr by 50% (4:2:0 subsampling)
    channels = { ycbcr_Img(:,:,1), ...
                 imresize(ycbcr_Img(:,:,2), 0.5, 'bilinear'), ...
                 imresize(ycbcr_Img(:,:,3), 0.5, 'bilinear') };
             
    % Store padded sizes for each channel
    paddedSizes = cell(1, 3);
    
    % Loop over each channel to pad boundaries to multiples of 8
    for c = 1:3
        % Calculate required row padding to reach multiple of 8
        padR = mod(8 - mod(size(channels{c}, 1), 8), 8);
        % Calculate required column padding to reach multiple of 8
        padC = mod(8 - mod(size(channels{c}, 2), 8), 8);
        % Post-pad channel boundaries using edge replication
        channels{c} = padarray(channels{c}, [padR, padC], 'replicate', 'post');
        % Save padded dimensions for current channel
        paddedSizes{c} = size(channels{c});
    end
end
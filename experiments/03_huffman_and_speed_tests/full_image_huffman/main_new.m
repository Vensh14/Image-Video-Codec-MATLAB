% Clear all workspace variables to start with a clean slate
clear; 
% Clear command window text
clc; 
% Close all open figure windows
close all; 

%% Add Paths to Search Folders
% Add external directory containing custom image compression & Huffman helper functions to MATLAB search path
addpath('I:\EEE\SEM_6\Vide_codec_Project\Image_huffman_for_full_image_try');
% Add external directory containing custom video compression helper functions to MATLAB search path
addpath('I:\EEE\SEM_6\Vide_codec_Project\Video_compression');

%% Select Processing Type
% Display top header decoration line for menu
disp('======================================');
% Display main title text
disp('        IMAGE / VIDEO COMPRESSION     ');
% Display bottom header decoration line for menu
disp('======================================');
% Display option 1 for user menu
disp('1. Image Compression');
% Display option 2 for user menu
disp('2. Video Compression');
% Prompt user to type an integer choice (1 or 2) from command window
choice = input('Enter your choice: ');

% Begin switch-case construct to branch execution based on user selection
switch choice
    %% =====================================================
    %                 IMAGE COMPRESSION
    % ======================================================
    case 1
        % Print section header for Image Compression mode
        fprintf('\n--- IMAGE COMPRESSION ---\n');
        
        % Open a graphical file chooser dialog to pick source image
        [filename, pathname] = uigetfile( ...
            {'*.png;*.jpg;*.jpeg;*.bmp;*.tif', ...
            'Image Files'}, ...
            'Select Colour Source Image');
        
        % Check if user canceled file dialog (returns 0)
        if isequal(filename,0)
            % Terminate execution with error message if no file chosen
            error('No image selected');
        end
        
        % Combine path and filename into a single full file path string
        imagePath = fullfile(pathname,filename);
        
        % Read pixel data from selected image path into array
        rgb_Img = imread(imagePath);
        
        % Check third dimension size to ensure image is full RGB (3 channels)
        if size(rgb_Img,3) < 3
            % Throw error if grayscale or single-channel image passed
            error('Please select RGB colour image');
        end
        
        % Confirm successful image loading in command window
        fprintf('Image selected successfully\n');
        
        % Generate standard 8x8 Discrete Cosine Transform (DCT) matrix
        T = dctmtx(8);
        
        % Print empty line separator
        disp(' ');
        % Display option 1 for image mode sub-menu
        disp('1. Fixed Quality');
        % Display option 2 for image mode sub-menu
        disp('2. Target Bitrate');
        % Prompt user for image compression sub-mode selection
        imageMode = input('Select image mode: ');
        
        % Start stopwatch timer to measure total compression runtime
        tic
        
        % Branch based on chosen image compression sub-mode
        switch imageMode
            case 1
                % Print empty line separator
                disp(' ');
                % Display quality selection option 1
                disp('1. Low Quality');
                % Display quality selection option 2
                disp('2. Medium Quality');
                % Display quality selection option 3
                disp('3. High Quality');
                % Prompt user to choose quality preset level
                q = input('Select quality: ');
                
                % Branch based on quality level selected
                switch q
                    case 1
                        % Set large quantization scale factor (heavy quantization / lower quality)
                        scale = 10;
                    case 2
                        % Set medium quantization scale factor
                        scale = 5;
                    case 3
                        % Set small quantization scale factor (fine quantization / high quality)
                        scale = 1;
                    otherwise
                        % Throw error for invalid menu input
                        error('Invalid selection');
                end
                
                % Execute image compression function with selected fixed scale
                [compressedSize, psnr_val, reconstructedRGB] = ...
                    image_compression_sub(rgb_Img,scale,T);
                
                % Store chosen scale as best scale output variable
                bestScale = scale;
                
            case 2
                % Prompt user to input target bit count budget
                targetBits = input('Enter target bits: ');
                
                % Call iterative search function to find scale matching target bit budget
                [bestScale, compressedSize, psnr_val, reconstructedRGB] = ...
                    compress_to_bitrate(rgb_Img,targetBits,T);
                
            otherwise
                % Throw error for invalid image mode menu input
                error('Invalid image mode');
        end
        
        % Calculate raw uncompressed size in bits (Total Pixels x 8 bits/byte)
        originalBits = numel(rgb_Img)*8;
        
        % Compute compression ratio (Original Bits / Compressed Bits)
        compressionRatio = originalBits/compressedSize;
        
        % Display summary results section header
        fprintf('\n========= IMAGE RESULT =========\n');
        % Print calculated/chosen quantization scale factor
        fprintf('Scale              : %.4f\n', bestScale);
        % Print compressed image size in bits
        fprintf('Compressed Size    : %d bits\n', compressedSize);
        % Print Peak Signal-to-Noise Ratio quality metric in dB
        fprintf('PSNR               : %.2f dB\n', psnr_val);
        % Print achieved compression ratio formatted as X:1
        fprintf('Compression Ratio  : %.2f : 1\n', compressionRatio);
        
        % Open new figure window for image visual inspection
        figure;
        
        % Create left subplot layout (1 row, 2 columns, position 1)
        subplot(1,2,1);
        % Render original input RGB image
        imshow(rgb_Img);
        % Add descriptive title to original image plot
        title('Original');
        
        % Create right subplot layout (1 row, 2 columns, position 2)
        subplot(1,2,2);
        % Render reconstructed output RGB image
        imshow(reconstructedRGB);
        % Add descriptive title to reconstructed image plot
        title('Reconstructed');
        
        % Stop stopwatch timer and store total elapsed execution time in seconds
        time = toc
        
        % === ADD HERE: Save Compressed Image ===
        % Extract filename without extension and directory path
        [~, baseFileName, ~] = fileparts(filename);
        
        % Construct destination full path for output image file
        outputImagePath = fullfile(pathname, sprintf('%s_compressed.png', baseFileName));
        
        % Write reconstructed image array out to file as PNG
        imwrite(reconstructedRGB, outputImagePath);
        
        % Print output file path confirmation to command window
        fprintf('Saved Compressed Image To : %s\n', outputImagePath);
        
        % Print execution elapsed time to command window
        fprintf('Time: %f.2', time);
        
    %% =====================================================
    %                 VIDEO COMPRESSION
    % ======================================================
    case 2
        % Print section header for Video Compression mode
        fprintf('\n--- VIDEO COMPRESSION ---\n');
        
        % 1. Select Video File
        % Open graphical file chooser dialog to pick source video
        [filename, pathname] = uigetfile( ...
            {'*.mp4;*.avi;*.mov', 'Video Files'}, ...
            'Select Video');
            
        % Check if user canceled file dialog
        if isequal(filename, 0)
            % Terminate execution with error message if no file chosen
            error('No video selected.');
        end
        
        % Combine path and filename into a single full video path string
        fullVideoPath = fullfile(pathname, filename);
        
        % Confirm selected video name to command window
        fprintf('Video selected: %s\n\n', filename);
        
        % 2. Define codecPath (directory where functions are located)
        % Commented-out explicit codecPath definition variable
        %codecPath = pathname; % or use your project folder: 'I:\EEE\SEM_6\Vide_codec_Project\Video_compression'
        
        % 3. Choose Video Mode
        % Display option 1 for video mode menu
        disp('1. Target Bitrate Mode');
        % Display option 2 for video mode menu
        disp('2. Target PSNR Mode');
        % Prompt user to choose video compression mode
        videoMode = input('Select video mode: ');
        
        % Branch execution based on chosen video mode
        switch videoMode
            case 1
                % Prompt user to type target bitrate in Mbps
                userBitrateMbps = input('Enter target bitrate in Mbps (e.g., 2.5): ');
                
                % Print status message before running bitrate control execution
                fprintf('\nRunning bitrate controlled compression...\n');
                
                % Execute video bitrate compression module with parameters
                video_bitrate_compression(fullVideoPath, userBitrateMbps, filename, pathname);
                
            case 2
                % Prompt user to type target PSNR in dB
                targetPSNR = input('Enter target PSNR in dB (e.g., 35): ');
                
                % Print status message before running PSNR control execution
                fprintf('\nRunning PSNR controlled compression...\n');
                
                % Execute video PSNR compression module with parameters
                video_psnr_compression(fullVideoPath, targetPSNR, filename, pathname);
                
            otherwise
                % Throw error for invalid video mode selection
                error('Invalid video mode');
        end
        
    otherwise
        % Throw error for invalid main menu choice
        error('Invalid choice');
end
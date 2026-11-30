function [frames, numFrames, frameRate] = read_video_frames(fullVideoPath)
% READ_VIDEO_FRAMES  Reads every frame of a video file into a cell array.
%
% REFACTOR NOTE: this exact "Step 1: Read Video Frames" block was
% duplicated verbatim in video_bitrate_compression.m and
% video_psnr_compression.m. It is now this one function.
%
%   fullVideoPath : path to the input video file
%
%   frames     : 1xN cell array, frames{i} is the i-th RGB frame
%   numFrames  : total number of frames read
%   frameRate  : the video's frame rate (frames per second)

    vidReader = VideoReader(fullVideoPath);
    % Open the video file for reading

    frames = {};
    frameIndex = 1;
    while hasFrame(vidReader)
        frames{frameIndex} = readFrame(vidReader);
        % Read frames one at a time until the video is exhausted
        frameIndex = frameIndex + 1;
    end

    numFrames = frameIndex - 1;
    % frameIndex was incremented one past the last frame, so subtract 1

    frameRate = vidReader.FrameRate;
    % Needed later to compute bitrate and to write the output video
end

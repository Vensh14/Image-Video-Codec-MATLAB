function outputPath = write_compressed_video(reconstructedFrames, numFrames, frameRate, filename, pathname, suffix)
% WRITE_COMPRESSED_VIDEO  Writes reconstructed frames out to an uncompressed
% AVI file named after the original input file plus a mode suffix.
%
% REFACTOR NOTE: this "Export File with Original Name" block was
% duplicated between video_bitrate_compression.m and
% video_psnr_compression.m, differing only in the suffix used
% ('compressed_bitrate' vs 'compressed_psnr'). It is now this one function.
%
%   reconstructedFrames : cell array of reconstructed RGB frames
%   numFrames            : number of frames to write
%   frameRate            : output video frame rate
%   filename             : original input filename (used to derive the output name)
%   pathname             : folder to write the output video into
%   suffix               : mode-specific suffix, e.g. 'compressed_bitrate' or 'compressed_psnr'
%
%   outputPath : full path to the written video file

    [~, baseFileName, ~] = fileparts(filename);
    outputFileName = sprintf('%s_%s.avi', baseFileName, suffix);
    outputPath = fullfile(pathname, outputFileName);
    % Build "<original name>_<suffix>.avi" in the same folder as the input

    vidWriter = VideoWriter(outputPath, 'Uncompressed AVI');
    vidWriter.FrameRate = frameRate;
    open(vidWriter);
    for i = 1:numFrames
        writeVideo(vidWriter, reconstructedFrames{i});
        % Write frames back out in their original order
    end
    close(vidWriter);
end

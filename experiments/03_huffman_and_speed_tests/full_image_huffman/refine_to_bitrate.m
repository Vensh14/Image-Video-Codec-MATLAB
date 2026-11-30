function [bestScale, bestSize, bestPSNR, bestRGB] = refine_to_bitrate(rgb_Img, targetBits, T, roughScale)
% Fine local search around roughScale to find the closest achievable size to targetBits

    searchWindow = 2;        % check +/- 2 around the rough scale binary search found
    stepSize = 0.005;         % fine granularity — adjust smaller if you have time budget
    
    scaleCandidates = (roughScale - searchWindow) : stepSize : (roughScale + searchWindow);
    scaleCandidates = scaleCandidates(scaleCandidates > 0);   % scale must stay positive

    bestGap = inf;
    bestScale = roughScale; bestSize = inf; bestPSNR = -inf; bestRGB = [];

    for s = scaleCandidates
        [sz, p, rgbOut] = image_compression_sub(rgb_Img, s, T);

        if sz <= targetBits                 % still respecting the "must not exceed" constraint
            gap = targetBits - sz;          % how far under budget
            if gap < bestGap
                bestGap = gap;
                bestScale = s; bestSize = sz; bestPSNR = p; bestRGB = rgbOut;
            end
        end
    end

    fprintf('Refined scale: %.4f | Size: %d (target %d, gap %d) | PSNR: %.2f dB\n', ...
        bestScale, bestSize, targetBits, targetBits-bestSize, bestPSNR);
end
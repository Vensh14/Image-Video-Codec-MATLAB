function newScale = update_scale_psnr_control(scale, psnrVal, targetPSNR, tolerance, kpSmall, kpMedium, kpLarge)
% UPDATE_SCALE_PSNR_CONTROL  Adjusts the quantization scale based on how far
% the last frame's achieved PSNR was from the target PSNR.
%
% REFACTOR NOTE: this exact "quality error update" block was copy-pasted
% three times inside video_psnr_compression.m - once each for the I-frame,
% P-frame, and B-frame encoding stages. It is now this one function, called
% from all three stages.
%
%   scale       : current quantization scale (before this update)
%   psnrVal     : PSNR (dB) actually achieved on the last frame
%   targetPSNR  : desired PSNR (dB)
%   tolerance   : dead-band in dB; errors smaller than this are ignored
%   kpSmall/kpMedium/kpLarge : proportional gains for small/medium/large errors
%
%   newScale : updated quantization scale, clamped to [0.01, 50.0]

    qualityErr = targetPSNR - psnrVal;
    % Positive means the frame came in BELOW target quality (so scale
    % should decrease, i.e. compress less, to raise PSNR)

    absErr = abs(qualityErr);

    if absErr > tolerance
        % Only correct if the error is bigger than the dead-band, to avoid
        % constantly jittering the scale for negligible quality differences
        gain = (absErr > 5.0) * kpLarge + (absErr <= 5.0 && absErr > 2.0) * kpMedium + (absErr <= 2.0) * kpSmall;
        % Bigger dB errors get a bigger proportional gain

        scale = scale - gain * qualityErr;
        % Proportional control step: S_(k+1) = S_k - gain * (targetPSNR - achievedPSNR)
    end

    newScale = max(0.001, min(50.0, scale));
    % Clamp to the same valid scale range used everywhere else in the codec
end

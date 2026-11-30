function newScale = update_scale_bitrate_control(scale, compressedSize, targetThisFrame, kpSmall, kpMedium, kpLarge)
% UPDATE_SCALE_BITRATE_CONTROL  Adjusts the quantization scale based on how
% far the last frame's compressed size was from its bit target.
%
% REFACTOR NOTE: this exact "error-based predictive update" block was
% copy-pasted three times inside video_bitrate_compression.m - once each
% for the I-frame, P-frame, and B-frame encoding stages. It is now this
% one function, called from all three stages.
%
%   scale            : current quantization scale (before this update)
%   compressedSize   : bits actually used to encode the last frame
%   targetThisFrame  : bit budget that frame was aiming for
%   kpSmall/kpMedium/kpLarge : proportional gains for small/medium/large errors
%
%   newScale : updated quantization scale, clamped to [0.01, 50.0]

    bitErrRel = (compressedSize - targetThisFrame) / targetThisFrame;
    % Relative error: positive means the frame used MORE bits than budgeted
    % (so scale should increase, i.e. compress harder)

    absErr = abs(bitErrRel);

    if absErr > 0.05
        % Only correct if the error is bigger than a small dead-band (5%),
        % to avoid constantly jittering the scale for negligible errors
        gain = (absErr > 0.30) * kpLarge + (absErr <= 0.30 && absErr > 0.10) * kpMedium + (absErr <= 0.10) * kpSmall;
        % Bigger errors get a bigger proportional gain, so large misses are
        % corrected faster while small misses are corrected gently

        scale = scale + gain * bitErrRel * scale;
        % Proportional control step: nudge the scale in the direction that
        % reduces the error, sized relative to both the gain and the current scale
    end

    newScale = max(0.001, min(50.0, scale));
    % Clamp to the same valid scale range used everywhere else in the codec
end

% Function definition: Dynamically updates quantization scale factor using proportional feedback error
function newScale = update_quant_scale(currentScale, targetVal, obtainedVal, mode)
    % Define two-tier proportional gain multiplier step-sizes
    kpLow  = 0.05; % Low gain for standard/small corrections
    kpHigh = 0.18; % High gain for aggressive corrections on large errors
    
    % Check whether the controller is operating in Bitrate or PSNR mode
    if strcmpi(mode, 'bitrate')
        % --- Bitrate Rate-Control Mode ---
        % Compute fractional relative bit error: (Obtained Bits - Target Bits) / Target Bits
        bitErrRel = (obtainedVal - targetVal) / targetVal;
        
        % Calculate absolute relative bit error for gain threshold selection
        absErr = abs(bitErrRel);
        
        % Apply deadband threshold: only update scale if relative error exceeds 0.5% (0.005)
        if absErr > 0.005
            % Select gain: kpHigh if error > 30%, else kpLow
            if absErr > 0.30
                gain = kpHigh;
            else
                gain = kpLow;
            end
            
            % Update scale: S_{k+1} = S_k + gain * relativeError * S_k
            newScale = currentScale + gain * bitErrRel * currentScale;
        else
            % Keep scale unchanged when error falls within convergence tolerance
            newScale = currentScale;
        end
        
    elseif strcmpi(mode, 'psnr')
        % --- PSNR Quality-Control Mode ---
        % Compute absolute quality error in dB: (Target PSNR - Obtained PSNR)
        qualityErr = targetVal - obtainedVal;
        
        % Calculate absolute quality error magnitude
        absErr = abs(qualityErr);
        
        % Set deadband error tolerance to 0.30 dB
        tolerance = 0.30;
        
        % Only update scale if quality deviation exceeds tolerance threshold
        if absErr > tolerance
            % Select gain: kpHigh if quality deviation > 5.0 dB, else kpLow
            if absErr > 5.0
                gain = kpHigh;
            else
                gain = kpLow;
            end
            
            % Update scale: S_{k+1} = S_k - gain * (Target PSNR - Obtained PSNR)
            newScale = currentScale - gain * qualityErr;
        else
            % Keep scale unchanged when PSNR is within target tolerance
            newScale = currentScale;
        end
        
    else
        % Throw error for invalid mode input string
        error('Invalid control mode. Use ''bitrate'' or ''psnr''.');
    end
    
    % Clamp updated scale factor within safe operational bounds [0.001, 50.0]
    newScale = max(0.001, min(50.0, newScale));
% End function definition
end
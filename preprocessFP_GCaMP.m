function [gc_dF_F, iso_denoised_detrend, gc_fit] = preprocessFP_GCaMP(gc, iso, fs, DetMotCorr, n) 
% preprocessedFP_GCaMP = filter and preprocess GCaMP photometry signals

arguments
    gc (:,1) double % GCaMP signal vector
    iso (:,1) double % Isosbestic control signal vector
    fs (1,1) double  % Sampling frequency in Hz
    DetMotCorr {mustBeNumericOrLogical} = true % Should detrend/motion-correct be performed?
    n (1,1) double {mustBeMember(n,[1 2])} = 1 % 1 = one-slope model; 2 = two-slope model
end
   
if numel(gc) ~= numel(iso)
    error("preprocessFP_GCaMP:InputLengthMismatch", ...
        "gc and iso must have the same number of samples.");
end

%% Outputs
%   gc_dF_F = processed GCaMP signal as percent dF/F
%   iso_denoised_detrend  = filtered and detrended isosbestic signal
%   gc_fit = fitted GCaMP rundown      

%% Low-pass filter
[b,a] = butter(2, 10/(fs/2), "low");
gc_denoised = filtfilt(b, a, gc);
iso_denoised = filtfilt(b, a, iso);

%% Remove signal rundown
tm = linspace(0, numel(gc)/fs, numel(gc))';
gc_fit = fit_GcIso_Slopes(gc_denoised, tm, n);
gc_denoised_detrend = gc_denoised - gc_fit; 
iso_fit = fit_GcIso_Slopes(iso_denoised, tm, n);
iso_denoised_detrend = iso_denoised - iso_fit; 

%% Motion correction 
if DetMotCorr
    mdl = fitlm(iso_denoised_detrend, gc_denoised_detrend);
    intercept = table2array(mdl.Coefficients(1,1));
    slope     = table2array(mdl.Coefficients(2,1));
    gc_est_motion = intercept + slope * iso_denoised_detrend; 
    gc_corrected = gc_denoised_detrend - gc_est_motion;
    
    gc_dF_F = 100*gc_corrected./gc_fit;
end

end
function [gc_dF_F, iso_denoised_detrend, gc_fit] = preprocessFP_GCaMP(gc, iso, fs, noDetMotCorr, n) 

% preprocessedFP_GCaMP = filter and preprocess GCaMP photometry signals

%% Inputs
%   gc = GCaMP signal vector
%   iso = isobestic control signal vector
%   fs = sampling frequency in Hz
%   noDetMotCorr - Processing option:
%       0 = detrend and motion-correct the signal
%       1 = return only the low-pass-filtered GCaMP signal
%   n = rundown fitting model passed to fit_GcIso_Slopes:
%       1 = one-slope model
%       2 = two-slope model

%% Outputs
%   gc_dF_F = processed GCaMP signal as percent dF/F
%   iso_denoised_detrend  = filtered and detrended isosbestic signal
%   gc_fit = fitted GCaMP rundown      

%% Low-pass filter
[b,a] = butter(2, 10/(fs/2), "low");
gc_denoised = filtfilt(b, a, gc);
iso_denoised = filtfilt(b, a, iso);

%% Remove signal rundown
tm = linespace(0, numel(gc)/fs, numel(gc));
gc_fit = fit_GcIso_Slopes(gc_denoised, tm, n)';
gc_denoised_detrend = gc_denoised - gc_fit; 
iso_fit = fit_GcIso_Slopes(iso_denoised, tm, n)';
iso_denoised_detrend = iso_denoised - iso_fit; 

%% Motion correction 
mdl = fitlm(iso_denoised_detrend, gc_denoised_detrend);
intercept = table2array(mdl.Coefficients(1,1));
slope     = table2array(mdl.Coefficients(2,1));
gc_est_motion = intercept + slope * iso_denoised_detrend; 
gc_corrected = gc_denoised_detrend - gc_est_motion;

gc_dF_F = 100*gc_corrected./gc_fit;

%% Option to return filtered signal without detrending or motion correction
if noDetMotCorr == 1
    gc_dF_F = gc_denoised;
end

end
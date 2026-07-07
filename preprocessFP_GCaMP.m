function [gc_dF_F, iso_denoised_detrend, gc_fit] = preprocessFP_GCaMP(gc, iso, fs, tm, noDetMotCorr, n) 

%% Filter
[b,a] = butter(2, 10/(fs/2), "low");
gc_denoised = filtfilt(b, a, gc);
iso_denoised = filtfilt(b, a, iso);

%% Get rid of signal rundown - detrend -> makes signals trend up during recording
gc_fit = fit_GcIso_Slopes(gc_denoised, tm, n)';
gc_denoised_detrend = gc_denoised - gc_fit; 
iso_fit = fit_GcIso_Slopes(iso_denoised, tm, n)';
iso_denoised_detrend = iso_denoised - iso_fit; 

%% Do motion correction 
mdl = fitlm(iso_denoised_detrend, gc_denoised_detrend);
intercept = table2array(mdl.Coefficients(1,1));
slope     = table2array(mdl.Coefficients(2,1));
gc_est_motion = intercept + slope * iso_denoised_detrend; 
gc_corrected = gc_denoised_detrend - gc_est_motion;

gc_dF_F = 100*gc_corrected./gc_fit; % compute dF/F

%% Skipping detrending and motion correction
if noDetMotCorr == 1; gc_dF_F = gc_denoised; end

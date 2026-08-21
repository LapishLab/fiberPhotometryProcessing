function [gc, iso] = preprocessFP_GCaMP(gc, iso, fs, opt) 
% preprocessedFP_GCaMP = filter and preprocess GCaMP photometry signals

arguments
    gc (:,1) double % GCaMP signal vector
    iso (:,1) double % Isosbestic control signal vector
    fs (1,1) double  % Sampling frequency in Hz
    opt.apply_lowpass {mustBeNumericOrLogical} = true
    opt.remove_rundown {mustBeNumericOrLogical} = true % Should detrend/motion-correct be performed?
    opt.motion_correct {mustBeNumericOrLogical} = true
    opt.n (1,1) double {mustBeMember(opt.n,[1 2])} = 1 % 1 = one-slope model; 2 = two-slope model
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
if opt.apply_lowpass
    [b,a] = butter(2, 10/(fs/2), "low");
    gc = filtfilt(b, a, gc);
    iso = filtfilt(b, a, iso);
end

%% Remove signal rundown
if opt.remove_rundown
    tm = linspace(0, numel(gc)/fs, numel(gc))';
    gc_fit = fit_GcIso_Slopes(gc, tm, opt.n);
    gc = gc - gc_fit; 
    iso_fit = fit_GcIso_Slopes(iso, tm, opt.n);
    iso = iso - iso_fit; 
end

%% Motion correction
if opt.motion_correct
    mdl = fitlm(iso, gc);
    intercept = table2array(mdl.Coefficients(1,1));
    slope     = table2array(mdl.Coefficients(2,1));
    gc_est_motion = intercept + slope * iso; 
    gc = gc - gc_est_motion;
end
%% Convert to dF/F
gc = (gc-mean(gc))/mean(gc);
iso = (iso-mean(iso))/mean(iso);

end
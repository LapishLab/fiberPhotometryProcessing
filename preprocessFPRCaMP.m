function [rc_dF_F, rc_zscore, iso_denoised_detrend, rc_fit, fittedIso] = ...
    preprocessFPRCaMP( ...
        rc, ...
        iso, ...
        fs, ...
        tm, ...
        noDetMotCorr, ...
        n, ...
        burnInTime, ...
        correctionMethod, ...
        IRLS_constant)

% preprocessFPRCaMP filters and preprocesses RCaMP photometry signals.

%% IRLS motion correction
% IRLS preprocessing method based on:
% Keevers, L. J., & Jean-Richard-Dit-Bressel, P. (2025).
% Obtaining artifact-corrected signals in fiber photometry via
% isosbestic signals, robust regression, and dF/F calculations.
% Neurophotonics, 12(2), 025003.
% https://doi.org/10.1117/1.NPh.12.2.025003

%% Inputs
%   rc = RCaMP signal vector
%   iso = isosbestic control signal vector
%   fs = sampling frequency in Hz
%   tm = time vector in seconds
%   noDetMotCorr = processing option:
%       0 = run full preprocessing
%       1 = return only low-pass-filtered RCaMP
%   n = rundown fitting model passed to fitGcIsoSlopes:
%       1 = one-slope model
%       2 = two-slope model
%   burnInTime = initial recording time to remove, in seconds
%   correctionMethod = artifact-correction method:
%       "linear" = fitlm-based linear correction
%       "irls"   = Tukey-bisquare IRLS fitting
%   IRLS_constant = robust regression tuning constant
%       Suggested default: 1.4
%       Only used when correctionMethod is "irls"

%% Outputs
%   rc_dF_F = processed RCaMP signal as percent dF/F
%   rc_zscore = z-scored processed RCaMP signal
%   iso_denoised_detrend = filtered and detrended isosbestic signal
%   rc_fit = fitted RCaMP rundown
%   fittedIso = isosbestic signal fitted to RCaMP for artifact correction

%% Convert inputs to column vectors
rc = double(rc(:));
iso = double(iso(:));
tm = double(tm(:));

correctionMethod = lower(string(correctionMethod));

%% Validate inputs
if numel(rc) ~= numel(iso) || numel(rc) ~= numel(tm)
    error('rc, iso, and tm must have the same number of samples.')
end

if burnInTime < 0
    error('burnInTime must be greater than or equal to zero.')
end

if ~ismember(correctionMethod, ["linear", "irls"])
    error('correctionMethod must be "linear" or "irls".')
end

if nargin < 9 || isempty(IRLS_constant)
    IRLS_constant = 1.4;
end

if IRLS_constant <= 0
    error('IRLS_constant must be greater than zero.')
end

%% Remove burn-in period before filtering
keepSamples = tm >= burnInTime;

if ~any(keepSamples)
    error('burnInTime removes the entire recording.')
end

rc = rc(keepSamples);
iso = iso(keepSamples);
tm = tm(keepSamples);

% Zero-based time used only for rundown fitting
fitTm = tm - tm(1);

%% Low-pass filter
cutoffFrequency = 10;

if cutoffFrequency >= fs/2
    error('Low-pass cutoff must be less than the Nyquist frequency.')
end

[b, a] = butter( ...
    2, ...
    cutoffFrequency/(fs/2), ...
    "low");

rc_denoised = filtfilt(b, a, rc);
iso_denoised = filtfilt(b, a, iso);

%% Option to return only filtered RCaMP
if noDetMotCorr == 1

    rc_dF_F = rc_denoised;
    rc_zscore = zscore(rc_dF_F);

    iso_denoised_detrend = [];
    rc_fit = [];
    fittedIso = [];

    return
end

%% Remove signal rundown
rc_fit = fitGcIsoSlopes(rc_denoised, fitTm, n);
rc_fit = double(rc_fit(:));

iso_fit = fitGcIsoSlopes(iso_denoised, fitTm, n);
iso_fit = double(iso_fit(:));

assert(isequal(size(rc_denoised), size(rc_fit)), ...
    'rc_denoised and rc_fit have different dimensions.')

assert(isequal(size(iso_denoised), size(iso_fit)), ...
    'iso_denoised and iso_fit have different dimensions.')

rc_denoised_detrend = rc_denoised - rc_fit;
iso_denoised_detrend = iso_denoised - iso_fit;

%% Artifact correction
switch correctionMethod

    case "linear"

        % Detrended linear correction
        mdl = fitlm( ...
            iso_denoised_detrend, ...
            rc_denoised_detrend);

        intercept = mdl.Coefficients.Estimate(1);
        slope = mdl.Coefficients.Estimate(2);

        fittedIso = ...
            intercept + slope .* iso_denoised_detrend;

        rc_corrected = ...
            rc_denoised_detrend - fittedIso;

        % Normalize using fitted RCaMP rundown
        rc_dF_F = ...
            100 .* rc_corrected ./ rc_fit;

    case "irls"

        % Robustly fit filtered isosbestic fluorescence to filtered RCaMP
        [irls_dFF, fittedIso] = IRLS_dFF( ...
            rc_denoised, ...
            iso_denoised, ...
            IRLS_constant);

        irls_dFF = double(irls_dFF(:));
        fittedIso = double(fittedIso(:));

        % Convert fractional dF/F to percent dF/F
        rc_dF_F = 100 .* irls_dFF;

end

%% Validate dF/F before z-scoring
if any(~isfinite(rc_dF_F))
    error( ...
        ['Processed RCaMP dF/F contains NaN or Inf values. ' ...
         'Check the fitted isosbestic denominator.'])
end

%% Z-score after dF/F calculation
rc_zscore = zscore(rc_dF_F);

end
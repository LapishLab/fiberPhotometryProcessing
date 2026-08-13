function [gc_dF_F, gc_zscore, iso_denoised_detrend, gc_fit, fittedIso] = ...
    preprocessFPGCaMP( ...
        gc, ...
        iso, ...
        fs, ...
        tm, ...
        noDetMotCorr, ...
        n, ...
        burnInTime, ...
        correctionMethod, ...
        IRLS_constant)

% preprocessFPGCaMP filters and preprocesses GCaMP photometry signals.

%% IRLS motion correction
% IRLS preprocessing method based on:
% Keevers, L. J., & Jean-Richard-Dit-Bressel, P. (2025).
% Obtaining artifact-corrected signals in fiber photometry via
% isosbestic signals, robust regression, and dF/F calculations.
% Neurophotonics, 12(2), 025003.
% https://doi.org/10.1117/1.NPh.12.2.025003

%% Inputs
%   gc = GCaMP signal vector
%   iso = isosbestic control signal vector
%   fs = sampling frequency in Hz
%   tm = time vector in seconds
%   noDetMotCorr = processing option:
%       0 = run full preprocessing
%       1 = return only low-pass-filtered GCaMP
%   n = rundown fitting model passed to fitGcIsoSlopes:
%       1 = one-slope model
%       2 = two-slope model
%   burnInTime = initial recording time to remove, in seconds
%   correctionMethod = artifact-correction method:
%       "linear" = current fitlm-based motion correction
%       "irls"   = Tukey-bisquare IRLS fitting
%   IRLS_constant = robust regression tuning constant
%       Suggested default: 1.4
%       Only used when correctionMethod is "irls"

%% Outputs
%   gc_dF_F = processed GCaMP signal as percent dF/F
%   gc_zscore = z-scored processed GCaMP signal
%   iso_denoised_detrend = filtered and detrended isosbestic signal
%   gc_fit = fitted GCaMP rundown
%   fittedIso = isosbestic signal fitted to GCaMP for artifact correction

%% Convert inputs to column vectors
gc = double(gc(:));
iso = double(iso(:));
tm = double(tm(:));

correctionMethod = lower(string(correctionMethod));

%% Validate inputs
if numel(gc) ~= numel(iso) || numel(gc) ~= numel(tm)
    error('gc, iso, and tm must have the same number of samples.')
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

gc = gc(keepSamples);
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

gc_denoised = filtfilt(b, a, gc);
iso_denoised = filtfilt(b, a, iso);

%% Option to return only filtered GCaMP
if noDetMotCorr == 1

    gc_dF_F = gc_denoised;
    gc_zscore = zscore(gc_dF_F);

    iso_denoised_detrend = [];
    gc_fit = [];
    fittedIso = [];

    return
end

%% Remove signal rundown
gc_fit = fitGcIsoSlopes(gc_denoised, fitTm, n);
gc_fit = double(gc_fit(:));

iso_fit = fitGcIsoSlopes(iso_denoised, fitTm, n);
iso_fit = double(iso_fit(:));

assert(isequal(size(gc_denoised), size(gc_fit)), ...
    'gc_denoised and gc_fit have different dimensions.')

assert(isequal(size(iso_denoised), size(iso_fit)), ...
    'iso_denoised and iso_fit have different dimensions.')

gc_denoised_detrend = gc_denoised - gc_fit;
iso_denoised_detrend = iso_denoised - iso_fit;

%% Artifact correction
switch correctionMethod

    case "linear"

        % Existing detrended linear motion correction
        mdl = fitlm( ...
            iso_denoised_detrend, ...
            gc_denoised_detrend);

        intercept = mdl.Coefficients.Estimate(1);
        slope = mdl.Coefficients.Estimate(2);

        fittedIso = ...
            intercept + slope .* iso_denoised_detrend;

        gc_corrected = ...
            gc_denoised_detrend - fittedIso;

        % Normalize using fitted GCaMP rundown
        gc_dF_F = ...
            100 .* gc_corrected ./ gc_fit;

    case "irls"

        % Robustly fit filtered isosbestic fluorescence to filtered GCaMP
        [irls_dFF, fittedIso] = IRLS_dFF( ...
            gc_denoised, ...
            iso_denoised, ...
            IRLS_constant);

        irls_dFF = double(irls_dFF(:));
        fittedIso = double(fittedIso(:));

        % Convert fractional dF/F to percent dF/F
        gc_dF_F = 100 .* irls_dFF;

end

%% Validate dF/F before z-scoring
if any(~isfinite(gc_dF_F))
    error( ...
        ['Processed dF/F contains NaN or Inf values. ' ...
         'Check the fitted isosbestic denominator.'])
end

%% Z-score after dF/F calculation
gc_zscore = zscore(gc_dF_F);
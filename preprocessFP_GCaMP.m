function [gc, iso] = preprocessFP_GCaMP(gc, iso, fs, opt) 
% preprocessedFP_GCaMP = filter and preprocess GCaMP photometry signals

arguments
    gc (:,1) double % GCaMP signal vector
    iso (:,1) double % Isosbestic control signal vector
    fs (1,1) double  % Sampling frequency in Hz
    opt.apply_lowpass {mustBeNumericOrLogical} = false
    opt.remove_rundown {mustBeNumericOrLogical} = true % Should detrend be performed?
    opt.motion_correct {mustBeNumericOrLogical} = true % Should motion-correct be performed?
    opt.n (1,1) double {mustBeMember(opt.n,[1 2])} = 2 % 1 = one-slope model; 2 = two-slope model (detrend)
    opt.plot = true % Create plots of each processing step
end
   
if numel(gc) ~= numel(iso)
    error("preprocessFP_GCaMP:InputLengthMismatch", ...
        "gc and iso must have the same number of samples.");
end

%% Outputs
%   gc_dF_F = processed GCaMP signal as percent dF/F
%   iso_denoised_detrend  = filtered and detrended isosbestic signal
%   gc_fit = fitted GCaMP rundown      

%% plot raw data
tm = linspace(0, numel(gc)/fs, numel(gc))';
if opt.plot
    clf;
    add_plot(gc, iso, tm, "Raw Data");
    legend('465 nm','415 nm')
end

%% Low-pass filter
if opt.apply_lowpass
    [b,a] = butter(2, 10/(fs/2), "low");
    gc = filtfilt(b, a, gc);
    iso = filtfilt(b, a, iso);

    if opt.plot
        add_plot(gc, iso, tm, "Low-pass filtered")
    end
end

%% Remove signal rundown
if opt.remove_rundown
    %Switch to new figure window for fit plot
    fig_num = gcf().Number;
    figure(fig_num+1);clf

    subplot(2,1,1)
    gc_fit = fit_exponential_decay(gc, n = opt.n);
    gc = gc - gc_fit;
    title('D-light fit')
    subplot(2,1,2)
    iso_fit = fit_exponential_decay(iso, n = opt.n);
    iso = iso - iso_fit;
    title('ISO fit')

    % Switch back to main figure
    figure(fig_num)
    if opt.plot
        add_plot(gc, iso, tm, "Bleach correction (exp fit)")
    end
end

%% Motion correction
if opt.motion_correct
    mdl = fitlm(iso, gc);
    intercept = table2array(mdl.Coefficients(1,1));
    slope     = table2array(mdl.Coefficients(2,1));
    gc_est_motion = intercept + slope * iso; 
    gc = gc - gc_est_motion;

    if opt.plot
        add_plot(gc, [], tm, "ISO correction")
    end
end
%% Convert to dF/F
%TODO: figure out how to convert to dF/F if no exponential fit
if opt.remove_rundown
    gc = gc ./ gc_fit;
    if opt.plot
        add_plot(gc, [] , tm, "dF/F")
    end
end



end

function add_plot(gc, iso, tm, title_str)
    nexttile; hold on
    plot(tm, gc)
    if ~isempty(iso)
        plot(tm, iso)
    end
    xlabel('Time (s)')
    title(title_str)
end

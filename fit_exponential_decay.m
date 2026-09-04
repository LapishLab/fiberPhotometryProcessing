function [fitted_signal, params, gof] = fit_exponential_decay(signal, opt)
% FIT_EXPONENTIAL_DECAY Fits a time-series signal to a single or double exponential decay.
%
% Syntax:
%   [fitted_signal, params, gof] = fit_exponential_decay(t, signal)
%   [fitted_signal, params, gof] = fit_exponential_decay(t, signal, ModelType="double")

    arguments
        signal (:,1) double {mustBeNumeric, mustBeReal}
        opt.n (1,1) double {mustBeMember(opt.n,[1 2])} = 2 % 1 = one-slope model; 2 = two-slope model
    end
    x = linspace(0, numel(signal)-1, numel(signal))';
    

    % Assumptions:
    % Decay is negative (bleaching decreases signal)
    % Plataue signal is greater or equal to 0

    % Base variables for initial estimation
    C_init = min(signal);
    C_max = mean(signal);
    C_min = 0;

    A_init = max(signal)-median(signal); 
    A_min = 0;
    A_max = max(signal);
    
    k_init = -1 / (numel(signal) * 0.1); % Guess it takes 10% of recording to reach 1/e signal
    k_min = -1; % Decay to 1/e signal takes at least 1 timestep
    k_max = 0; % Decay is negative


    % if opt.n == 1
    %     % Model: y = A*exp(-k*t) + C
    %     decay_model = fittype('A * exp(-k * t) + C', 'independent', 't', 'dependent', 'y');
    %     opts = fitoptions(decay_model);
    % 
    %     init_A = max_sig - init_C;
    %     init_k = 1 / span_t;
    % 
    %     opts.StartPoint = [init_A, init_C, init_k]; % Alphabetical order: A, C, k
    %     % opts.Lower =; 
    % 
    % else
        % Model: y = A1*exp(k1*t) + A2*exp(k2*t) + C
        decay_model = fittype('A1 * exp(k1 * t) + A2 * exp(k2 * t) + C', ...
            'independent', 't', 'dependent', 'y');
        opts = fitoptions(decay_model);

        % Alphabetical order: A1, A2, C, k1, k2
        opts.StartPoint = [A_init/2, A_init/2, C_init, k_init*2, k_init]; 
        opts.Lower = [A_min, A_min, C_min, k_min, k_min];
        opts.Upper = [A_max, A_max, C_max, k_max, k_max];
    % end

    % Perform the fit
    [fit_object, gof] = fit(x, signal, decay_model, opts);

    % Extract fitted values
    fitted_signal = feval(fit_object, x);
    
    % Package parameters into a clean structure dynamically
    coeff_names = coeffnames(fit_object);
    coeff_vals = coeffvalues(fit_object);
    for i = 1:numel(coeff_names)
        params.(coeff_names{i}) = coeff_vals(i);
    end

    % Plot the original data against the fit
    hold on
    plot(x, signal, 'b'); hold on;
    plot(x, fitted_signal, 'r');
    grid on;
    xlabel('Inds');
    ylabel('Fluorescence Intensity');
    legend('signal', 'fit');

end

% Custom validation function for matching sizes
function mustBeSameSize(a, b)
    if ~isequal(size(a), size(b))
        throwAsCaller(MException('Validation:SizeMismatch', 'Signal and time vectors must be the same size.'));
    end
end

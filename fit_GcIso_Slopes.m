function [fitResult, mdl, gof] = fit_GcIso_Slopes(gc,t,n)

%fit_GcIso_Slopes = fit one or two slope photo-bleaching rundown

%% Inputs
%   gc = photometry signal as N-by-1 column vector
%   t = time in seconds as an N-by-1 column vector
%   n = fitting model:
%       1 = single negative linear slope
%       2 = continuous two-slope model with breakpoint at 30 seconds

%% Outputs
%   fitResult = fitted signal evaluated at each value of t
%   mdl = MATLAB fitted-model object
%   gof = goodness-of-fit statistics

timeRange = t(end) - t(1);
initialSlope = -abs((gc(end) - gc(1)) / timeRange);

%% Select fitting model
switch n

    case 1 
        ft = fittype( ...
            @(m, b, x) m*x + b, ...
            'independent', 'x', ...
            'coefficients', {'m', 'b'});
        opts = fitoptions(ft);
        opts.StartPoint = [initialSlope, mean(gc, 'omitnan')];
        opts.Lower = [-Inf, -Inf];
        opts.Upper = [0, Inf];

    case 2 
        tb = 30;
        ft = fittype( ...
            @(m1, b1, m2, x) ...
            (x <= tb).*(m1*x + b1) + ...
            (x > tb).*(m2*x + (m1 - m2)*tb + b1), ...
            'independent', 'x', ...
            'coefficients', {'m1', 'b1', 'm2'});
        opts = fitoptions(ft);
        opts.StartPoint = [ ...
            -abs((gc(end)-gc(1))/(t(end)-t(1))), ...
            mean(gc), ...                          
            -abs((gc(end)-gc(1))/(t(end)-t(1)))];   
        opts.Lower = [-Inf, -Inf, -Inf];
        opts.Upper = [0, Inf, 0];
    
    otherwise
        error('n must be 1 or 2.')

end

[mdl, gof] = fit(t, gc, ft, opts);
fitResult = feval(mdl, t); 
fitResult = fitResult(:); % make sure row vector is returned

end


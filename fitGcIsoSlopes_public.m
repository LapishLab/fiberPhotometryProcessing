function [fitResult, mdl, gof] = fitGcIsoSlopes_public(gc,t,n)
gc = gc(:); % input must be column vectors
t = t(:);

if nargin < 3 || isempty(n) % checking input for slope
    n = 1;
end

timeRange = t(end) - t(1);
initialSlope = -abs((gc(end) - gc(1)) / timeRange); % estimate an initial negative slope

%% Select fitting model
switch n

    case 1 % one-slope linear model
        ft = fittype( ...
            @(m, b, x) m*x + b, ...
            'independent', 'x', ...
            'coefficients', {'m', 'b'});
        opts = fitoptions(ft);
        opts.StartPoint = [initialSlope, mean(gc, 'omitnan')];
        opts.Lower = [-Inf, -Inf]; % constrain slope to be negative
        opts.Upper = [0, Inf];

    case 2 % two-slope continuous piecewise-linear mode with breakpoint at 30 secs
        tb = 30;
        ft = fittype( ...
            @(m1, b1, m2, x) ...
            (x <= tb).*(m1*x + b1) + ...
            (x > tb).*(m2*x + (m1 - m2)*tb + b1), ...
            'independent', 'x', ...
            'coefficients', {'m1', 'b1', 'm2'});
        opts = fitoptions(ft);
        opts.StartPoint = [ ...
            -abs((gc(end)-gc(1))/(t(end)-t(1))), ... % m1 < 0
            mean(gc), ...                           % b1
            -abs((gc(end)-gc(1))/(t(end)-t(1)))];   % m2 < 0
        opts.Lower = [-Inf -Inf -Inf];  % constrain both slopes to be negative
        opts.Upper = [ 0  Inf 0];
        opts.Lower = [-Inf, -Inf, -Inf];
        opts.Upper = [0, Inf, 0];

end

[mdl, gof] = fit(t, gc, ft, opts); % fit piecewise linear
fitResult = feval(mdl, t); % make time series

end


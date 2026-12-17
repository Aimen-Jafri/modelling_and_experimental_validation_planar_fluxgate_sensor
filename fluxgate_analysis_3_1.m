%% Fluxgate frequency sweep analysis
% CH1 = function generator (phase reference)
% CH3 = sensor output (INA849D)
% CH4 = excitation current across 1R shunt [A]
% Signal processing: harmonic regression (lock-in demodulation)

clear; close all; clc;

%% Extracting data from folders
rootFolder   = fullfile(pwd, 'core_3_1');
outputFolder = fullfile(pwd, 'frequency_analysis_output');
figureFolder = fullfile(outputFolder, 'figures');
tableFolder  = fullfile(outputFolder, 'tables');
if ~isfolder(figureFolder), mkdir(figureFolder); end
if ~isfolder(tableFolder),  mkdir(tableFolder);  end

K = 6;  % number of harmonics to fit (f through 6f)

% Figure settings
cfgTag     = '3_1';      % core configuration (used in file names)
selCurrent = '181mA';    % current shown in the figures


% was active during BNC measurement (50 kHz and some 75 kHz folders).
config = [ ...
  
  struct('folder','75k_127mA',  'fexc',75e3,  'I_exc_rms','127mA', 'label','75 kHz, 127 mA'), ...
  struct('folder','75k_150mA',  'fexc',75e3,   'I_exc_rms','150mA', 'label','75 kHz, 150 mA'), ...
  struct('folder','75k_181mA',  'fexc',75e3,   'I_exc_rms','181mA', 'label','75 kHz, 181 mA'), ...
  struct('folder','100k_127mA', 'fexc',100e3,  'I_exc_rms','127mA', 'label','100 kHz, 127 mA'), ...
  struct('folder','100k_150mA', 'fexc',100e3,  'I_exc_rms','150mA', 'label','100 kHz, 150 mA'), ...
  struct('folder','100k_181mA', 'fexc',100e3,  'I_exc_rms','181mA', 'label','100 kHz, 181 mA') ...
];

%% ── Run analysis ─────────────────────────────────────────────
results = struct([]);
ri = 0;

for k = 1:numel(config)
    folder = fullfile(rootFolder, config(k).folder);
    if ~isfolder(folder)
        fprintf('Skipping (folder not found): %s\n', config(k).folder);
        continue;
    end

    R = analyseSweep(folder, config(k).fexc, K);

    if isempty(R.B)
        fprintf('  No usable files.\n');
        continue;
    end

    ri = ri + 1;
    R.I_exc_rms    = config(k).I_exc_rms;
    R.label     = config(k).label;
    R.frequency = config(k).fexc;
    if ri == 1, results = R; else, results(ri) = R; end

    name = regexprep(config(k).label, '[^a-zA-Z0-9]', '_');
    writetable(R.table, fullfile(tableFolder, [name '.csv']));
end

if isempty(results)
    error('No results. Check rootFolder and folder names.');
end

%% ── Summary table ────────────────────────────────────────────
T = table( ...
    string({results.label})', ...
    [results.frequency]'/1e3, ...
    arrayfun(@(r) mean(r.I_exc)*1e3, results)', ...
    [results.sensitivity_mV_per_uT]', ...
    [results.R2]', ...
    'VariableNames', {'Dataset','Freq_kHz','Mean_Iexc_mA','S_mVperuT','R2'});
disp(T);
writetable(T, fullfile(tableFolder, 'sensitivity_summary.csv'));

%% Figure: current stability (top) + signed 2f response (bottom), shared x-axis
freqs = [50e3 75e3 100e3];
figW = 16; figH = 14;            % taller, for two stacked plots [cm]

fig = figure('Color','w','Units','centimeters','Position',[2 2 figW figH]);
tl = tiledlayout(fig, 2, 1, 'TileSpacing','compact', 'Padding','compact');

% ---- Top: excitation current stability ----
ax1 = nexttile(tl); hold(ax1,'on'); grid(ax1,'on'); box(ax1,'on');
for k = 1:numel(freqs)
    idx = find([results.frequency] == freqs(k) & ...
        strcmp({results.I_exc_rms}, selCurrent), 1);
    if isempty(idx), continue; end
    R = results(idx);
    colour = freqColour(R.frequency);
    plot(ax1, R.B, 1000*R.I_exc, '-o', 'Color',colour, 'MarkerFaceColor',colour, ...
        'MarkerSize',4, 'LineWidth',1.2, 'DisplayName',sprintf('%g kHz',R.frequency/1e3));
    yline(ax1, mean(1000*R.I_exc), '--', 'Color',colour, ...
        'LineWidth',1, 'HandleVisibility','off');
end
ylabel(ax1, 'Excitation current I_{RMS} (mA)');
legend(ax1, 'Location','best');

% ---- Bottom: signed 2f response with linear regression ----
ax2 = nexttile(tl); hold(ax2,'on'); grid(ax2,'on'); box(ax2,'on');
yline(ax2, 0,'k:','HandleVisibility','off');
xline(ax2, 0,'k:','HandleVisibility','off');
for k = 1:numel(freqs)
    idx = find([results.frequency] == freqs(k) & ...
        strcmp({results.I_exc_rms}, selCurrent), 1);
    if isempty(idx), continue; end
    R = results(idx);
    colour = freqColour(R.frequency);
    scatter(ax2, R.B, 1000*R.V2f_signed, 30, colour, 'filled', ...
        'DisplayName',sprintf('%g kHz data',R.frequency/1e3));
    plot(ax2, R.B, 1000*R.V2f_fit, 'Color',colour, 'LineWidth',1.5, ...
        'DisplayName',sprintf('%g kHz fit (R^2 = %.3f)',R.frequency/1e3,R.R2));
end
xlabel(ax2, 'Applied magnetic field B_{ext} (\muT)');
ylabel(ax2, 'Signed U_{2f} (mV peak)');
ylim(ax2, [-500 500]); yticks(ax2, -500:100:500);   % more ticks: 50 mV steps
legend(ax2, 'Location','northwest');

% ---- Shared x-axis ----
linkaxes([ax1 ax2], 'x');
xlim(ax2, [-100 100]); xticks(ax2, -100:20:100);
xticks(ax1, -100:20:100); xticklabels(ax1, {});   % no x labels on top plot

set([ax1 ax2], 'FontName','Arial', 'LineWidth',0.8);
fontsize(fig, 10, 'points');
exportgraphics(fig, fullfile(figureFolder, sprintf('Combined_%s_%s.pdf', cfgTag, selCurrent)), ...
    'ContentType','vector');
exportgraphics(fig, fullfile(figureFolder, sprintf('Combined_%s_%s.png', cfgTag, selCurrent)), ...
    'Resolution',300);

%% ════════════════════════════════════════════════════════════
%% Local functions
%% ════════════════════════════════════════════════════════════

function R = analyseSweep(folder, fexc, K)
% Processes all CSV files in folder, extracts signed 2f response per field.

    files = dir(fullfile(folder,'*.csv'));
    files = files(~contains(lower({files.name}),'fft'));

    B_all     = [];
    I_all     = [];
    Vpp_all   = [];
    C2_all    = complex([]);
    noise_all = [];

    for n = 1:numel(files)
        B = fieldFromFilename(files(n).name);
        if isnan(B), continue; end

        try
            [t, Y] = readRigolCSV(fullfile(folder, files(n).name));
        catch ME
            warning('Skipping %s: %s', files(n).name, ME.message);
            continue;
        end

        if size(Y,2) < 3
            warning('Skipping %s: fewer than 3 channels.', files(n).name);
            continue;
        end

        ch1 = Y(:,1);
        ch3 = Y(:,3);
        ch4 = Y(:, min(4, size(Y,2)));

        % Build harmonic basis: [1, cos(hft), sin(hft)] for h=1..K
        X = ones(numel(t), 1);
        for h = 1:K
            X = [X, cos(2*pi*h*fexc*t), sin(2*pi*h*fexc*t)]; %#ok<AGROW>
        end

        b1 = X \ ch1;
        b3 = X \ ch3;
        b4 = X \ ch4;

        % Complex phasors — A+jB convention: columns are [1, cos, sin, cos2, sin2, ...]
        % Fundamental: indices 2,3 → second harmonic: indices 4,5
        C1ref = b1(2) + 1i*b1(3);   % CH1 fundamental
        C2    = b3(4) + 1i*b3(5);   % CH3 second harmonic
        
        if abs(C1ref) < 0.1
        % CH1 not recorded for a file — fall back to CH4
        C4ref = b4(2) + 1i*b4(3);
            if abs(C4ref) < 0.1
                warning('Both CH1 and CH4 too small in %s — skipping.', files(n).name);
                continue;
            end
            C2ref = C2 * exp(+1i * 2 * angle(C4ref));
            fprintf('CH4 phase reference used: %s\n', files(n).name);
        else
            C2ref = C2 * exp(+1i * 2 * angle(C1ref));
        end

        % multiply by exp(+j*2*phi_1) to derotate the double-frequency phase

        B_all(end+1,1)     = B;
        I_all(end+1,1)     = std(ch4);
        Vpp_all(end+1,1)   = max(ch3) - min(ch3);
        C2_all(end+1,1)    = C2ref;
        noise_all(end+1,1) = std(ch3 - X*b3);
    end

    % Empty struct if no data
    R = struct('B',[],'I_exc',[],'CH3_Vpp',[], ...
        'V2f_complex',complex([]),'V2f_signed',[],'V2f_fit',[], ...
        'sensitivity_mV_per_uT',NaN,'R2',NaN,'residualStd_uV',NaN, ...
        'table',table());
    if isempty(B_all), return; end

    % Average repeated measurements at each field value
    B   = unique(B_all);
    nB  = numel(B);
    mI  = zeros(nB,1);
    mVpp= zeros(nB,1);
    mC2 = complex(zeros(nB,1));
    mN  = zeros(nB,1);
    cnt = zeros(nB,1);

    for q = 1:nB
        idx      = B_all == B(q);
        mI(q)    = mean(I_all(idx));
        mVpp(q)  = mean(Vpp_all(idx));
        mC2(q)   = mean(C2_all(idx));
        mN(q)    = mean(noise_all(idx));
        cnt(q)   = sum(idx);
    end

    if numel(B) < 3
        warning('Fewer than 3 field points in %s.', folder);
        return;
    end

    % Complex linear fit → response axis in the complex plane
    pC           = polyfit(B, mC2, 1);
    complexSlope = pC(1);
    if abs(complexSlope) < eps
        warning('Near-zero slope in %s.', folder);
        return;
    end
    axisVec = complexSlope / abs(complexSlope);  % unit vector along response

    % Zero offset: use measured B=0 point (not fitted intercept)
    % This guarantees V2f = 0 at B=0 by construction, removing any DC bias.
    idx0 = find(B == 0, 1);
    if ~isempty(idx0)
        C0 = mC2(idx0);
    else
        C0 = pC(2);   % fallback if B=0 was not measured
        warning('No B=0 measurement in %s — using fitted intercept.', folder);
    end

    % Project onto response axis
    rotated  = (mC2 - C0) * conj(axisVec);
    V2signed = real(rotated);   % signed sensor response [V peak]
    Vperp    = imag(rotated);   % should be ~0 if phase correction is good

    % Linear fit for sensitivity
    p        = polyfit(B, V2signed, 1);
    Vfit     = polyval(p, B);
    residual = V2signed - Vfit;
    SStot    = sum((V2signed - mean(V2signed)).^2);
    R2       = 1 - sum(residual.^2) / max(SStot, eps);

    fprintf('  S = %.4f mV/µT   R² = %.4f   axis = %.1f deg\n', ...
        p(1)*1e3, R2, angle(axisVec)*180/pi);

    R.B                      = B;
    R.I_exc                  = mI;
    R.CH3_Vpp                = mVpp;
    R.V2f_complex            = mC2;
    R.V2f_signed             = V2signed;
    R.V2f_fit                = Vfit;
    R.sensitivity_mV_per_uT  = p(1) * 1e3;
    R.R2                     = R2;
    R.residualStd_uV         = std(residual) * 1e6;

    R.table = table(B, cnt, mI, mVpp, ...
        real(mC2), imag(mC2), abs(mC2), ...
        V2signed, Vperp, Vfit, mN, ...
        'VariableNames', {'B_uT','Count','I_exc_A','CH3_Vpp_V', ...
        'C2_Re_V','C2_Im_V','C2_Mag_V', ...
        'V2f_Signed_V','V2f_Perp_V','V2f_Fit_V','NoiseRMS_V'});
end

function B = fieldFromFilename(filename)
    [~,name] = fileparts(filename);
    tok = regexp(name, '^(0-)?(\d+)', 'tokens', 'once');
    if isempty(tok), B = NaN; return; end
    B = str2double(tok{2});
    if ~isempty(tok{1}), B = -B; end
end

function [t, Y] = readRigolCSV(filename)
    hdr  = string(readcell(filename, 'Range','1:1'));
    M    = readmatrix(filename);
    tCol = find(contains(hdr, 'Time(s)', 'IgnoreCase', true), 1);

    if ~isempty(tCol)
        chCols = setdiff(1:size(M,2), tCol, 'stable');
        chCols = chCols(1:min(4, numel(chCols)));
        t = M(:, tCol);
        Y = M(:, chCols);
    else
        Y  = M(:, 1:min(4, size(M,2)));
        h0 = hdr(contains(hdr,'t0'));
        hi = hdr(contains(hdr,'tInc'));
        if isempty(h0) || isempty(hi)
            error('No time column or t0/tInc metadata in %s.', filename);
        end
        t0 = str2double(regexp(char(h0(1)), 't0\s*=\s*([-+0-9.eE]+)', 'tokens','once'));
        dt = str2double(regexp(char(hi(1)), 'tInc\s*=\s*([-+0-9.eE]+)', 'tokens','once'));
        t  = t0 + dt*(0:size(Y,1)-1)';
    end

    ok = all(isfinite([t, Y]), 2);
    t  = t(ok);
    Y  = Y(ok, :);
end

function c = freqColour(f)
    if     f == 50e3, c = [31  119 180]/255;   % blue
    elseif f == 75e3, c = [255 127  14]/255;   % orange
    else,             c = [ 44 160  44]/255;   % green
    end
end

function m = markerForFrequency(f)
    if     f == 50e3, m = 'o';
    elseif f == 75e3, m = '^';
    else,             m = 's';
    end
end
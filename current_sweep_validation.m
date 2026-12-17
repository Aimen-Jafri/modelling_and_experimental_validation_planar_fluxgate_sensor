%% 3-1: measured vs simulated (100 kHz) — current validation
clear; clc; close all;

G = -2;                                        % sign convention x INA gain
simFile = {'sweep_3_1_100kHz_180mA.mat', ...   % 127 mA RMS
           'sweep_3_1_100kHz_212mA.mat', ...   % 150 mA RMS
           'sweep_3_1_100kHz_256mA.mat', ...   % 181 mA RMS
           'sweep_3_1_100kHz.mat'};            % 0.3 A peak = 212 mA RMS
sens_3_1 = [3.822 4.2289 4.4984];              % measured, 100 kHz: 127, 150, 181 mA RMS

%% Simulated sensitivities (uncalibrated)
sens_sim = zeros(1,4);
for i = 1:4
    Sim   = load(simFile{i}, 'Bfield_list', 'results');
    V_out = G * Sim.results(:) * 1e3;                     % amplified output [mV]
    p     = polyfit(Sim.Bfield_list(:), V_out, 1);
    sens_sim(i) = p(1);                                   % [mV/uT]
end

%% Calibration factors and deviation table
k75  = 3.37;                                   % from frequency validation (75 kHz, 181 mA)
k100 = sens_3_1(3) / sens_sim(3);              % 100 kHz, 181 mA (match by construction)
k_list = [k75, k100];
k_name = {'k75  (75 kHz)', 'k100 (100 kHz)'};

fprintf('\nUncalibrated S_sim [mV/uT]: %s\n', mat2str(sens_sim,3));
fprintf('%-16s %6s   %9s %9s %9s\n', 'Calibration','k','127 mA','150 mA','181 mA');
for j = 1:2
    d = 100 * (k_list(j)*sens_sim(1:3) - sens_3_1) ./ sens_3_1;
    fprintf('%-16s %6.2f   %+8.1f%% %+8.1f%% %+8.1f%%\n', k_name{j}, k_list(j), d);
end

%% Plot: (a) uncalibrated, (b) calibrated with k75
lbl    = {'127', '150', '181', '212'};
data   = {sens_sim, k75*sens_sim};
ptitle = {'(a) Uncalibrated', sprintf('(b) Calibrated (k = %.2f)', k75)};
yTop   = 1.15 * max([k75*sens_sim, sens_3_1]);  % same y-scale in both panels

figure('Color','w','Position',[100 100 1100 420]);
t = tiledlayout(1,2,'TileSpacing','compact','Padding','compact');

for pnl = 1:2
    nexttile;
    Y = nan(4,2);
    Y(:,1)   = data{pnl}';                     % simulated: all four
    Y(1:3,2) = sens_3_1';                      % measured: 127, 150, 181

    b = bar(1:4, Y, 'grouped', 'BarWidth', 0.8);
    b(1).FaceColor = [31 119 180]/255;         % blue = simulated
    b(2).FaceColor = [255 127 14]/255;         % orange = measured

    for j = 1:2                                % value labels
        xt = b(j).XEndPoints;  yt = b(j).YEndPoints;
        for i = find(~isnan(yt))
            text(xt(i), yt(i), sprintf('%.2f', yt(i)), 'HorizontalAlignment','center', ...
                'VerticalAlignment','bottom', 'FontName','Arial', 'FontSize',9);
        end
    end

    grid on; box on;
    xticks(1:4); xticklabels(lbl);
    ylim([0 yTop]);
    title(ptitle{pnl}, 'FontWeight','bold');
    set(gca,'FontName','Arial','FontSize',11,'LineWidth',1);
end

legend({'Simulated', 'Measured'}, 'Location','northwest');
xlabel(t, 'Excitation current (mA RMS)', 'FontName','Arial', 'FontSize',11);
ylabel(t, 'Sensitivity (mV/\muT)',       'FontName','Arial', 'FontSize',11);

exportgraphics(gcf,'CurrentValidation_3_1.pdf','ContentType','vector');
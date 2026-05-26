clear all
close all
%% load CO2 data
load('input\CO2_intensity.mat') % kg/kWh
%%
folder = pwd;       % change to your folder (or use pwd)
d = dir(fullfile(folder,'\output', "*.mat")); % find all .mat files
%%
N = numel(d);
T = table('Size',[0 9], ...
          'VariableTypes',["double","double","double","double","double","double","double","double","double"], ...
          'VariableNames',["alpha","beta","gamma","optimal V","capex+opex","CO2","P","TSS","MipGap"]);
%%
invest_pv=0.2870; % kEUR/y note: WTES matlab code did not account for pv investment in total cost
for k = 1:N
    fname = fullfile(d(k).folder, d(k).name);
    % load file into a struct (avoids polluting workspace)
    data = load(fname);
    % extract numeric substrings (handles optional sign and decimals)
    numStrs = regexp(d(k).name, '[-+]?\d+(\.\d+)?', 'match');
    numStrs=str2double(numStrs)/10;
    alpha=numStrs(1);
    beta=numStrs(2);
    gamma=numStrs(3);
    V=data.V_WTES;
    cost=(data.cost+invest_pv)*1000;
    CO2=data.co2_emission;
    selfsuff=data.selfsuff;
    P=data.P;
    MipGap=data.MipGap;
    T(end+1,:) = table(alpha,beta,gamma,V,cost,CO2,P,selfsuff,MipGap);   % append one new row
end
%% save pareto front data
T.Index = (0:height(T)-1)';
T = movevars(T, 'Index', 'Before', 1);
writetable(T, "pareto_summary_WTES.csv", "Delimiter", ";");



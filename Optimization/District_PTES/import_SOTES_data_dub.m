
%% Set up the Import Options and import the data
opts = delimitedTextImportOptions("NumVariables", 31);

% Specify range and delimiter
opts.DataLines = [2, Inf];
opts.Delimiter = ";";

% Specify column names and types
opts.VariableNames = ["timestamp", "air_temp", "RHe", "wind_vel", "ghi", "dhi", "dni", "Unnamed_7", "Unnamed_8", "Unnamed_9", "Unnamed_10", "Unnamed_11", "elec_load", "Unnamed_13", "heat_load", "Unnamed_15", "heat_load_dhw", "Unnamed_17", "Unnamed_18", "cool_load", "Unnamed_20", "heat_supply_temp", "heat_supply_temp_dhw", "cool_supply_temp", "elec_load_1", "Unnamed_25", "Unnamed_26", "CO2_intensity", "Irrad", "net_demand", "ground_temp"];
opts.VariableTypes = ["datetime", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double"];

% Specify file level properties
opts.ExtraColumnsRule = "ignore";
opts.EmptyLineRule = "read";

% Specify variable properties
opts = setvaropts(opts, "timestamp", "InputFormat", "yyyy-MM-dd HH:mm:ss", "DatetimeFormat", "preserveinput");

% Import the data
data_all = readtimetable("input\data_PTES_PP1_1h.csv", opts, "RowTimes", "timestamp");


%% Clear temporary variables
clear opts
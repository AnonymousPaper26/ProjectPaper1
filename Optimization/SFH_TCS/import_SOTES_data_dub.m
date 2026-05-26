
%% Set up the Import Options and import the data
opts = delimitedTextImportOptions("NumVariables", 25);

% Specify range and delimiter
opts.DataLines = [2, Inf];
opts.Delimiter = ";";

% Specify column names and types
opts.VariableNames = ["timestamp", "air_temp", "RHe", "wind_vel", "ghi", "dhi", "dni", "Unnamed_7", "elec_load", "Unnamed_9", "Unnamed_10", "Unnamed_11", "Unnamed_12", "heat_load", "Unnamed_14", "heat_load_dhw", "Unnamed_16", "Unnamed_17", "heat_supply_temp", "heat_supply_temp_dhw", "Unnamed_20", "CO2_intensity", "POA", "Irrad", "ground_temp"];
opts.VariableTypes = ["datetime", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double", "double"];

% Specify file level properties
opts.ExtraColumnsRule = "ignore";
opts.EmptyLineRule = "read";

% Specify variable properties
opts = setvaropts(opts, "timestamp", "InputFormat", "yyyy-MM-dd HH:mm:ss", "DatetimeFormat", "preserveinput");

% Import the data
data_all = readtimetable("input\data_TCS_DHW_SFH_PP1_1h.csv", opts, "RowTimes", "timestamp");


%% Clear temporary variables
clear opts
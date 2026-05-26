close all;
clear all;

%% load data
import_SOTES_data_dub;

%% input data
Ts_sh        = 35;      % space heating supply temperature (C)
Ts_dhw       = 55;      % domestic hot water supply temperature (C)

% for ASHP
c0 = 0.046466474; % the coefficient is the same for both SFH and District
c1 = 0.007710169; % the coefficient is the same for both SFH and District
% for CO2 HP
cc0 = 0.02697079;
cc1 = 0.00289568;
%% Data import
irradiation=data_all.Irrad;         % solar radiation
SH_Demand=data_all.heat_load;       % space heating
DHW_Demand=data_all.heat_load_dhw;  % domestic hot water
Power_Demand=data_all.elec_load;    % electricity
CO2 = data_all.CO2_intensity;       % CO2 intensity of electricity.
Taa  = data_all.air_temp;           % air temperature.
wind_vel =data_all.wind_vel;        % wind velocity
ghi = data_all.ghi;
ground_temp=data_all.ground_temp;

%% resample data
dt=8;   % time resolution in hours
Horizon=floor(8760/dt); % hours

data=[SH_Demand,DHW_Demand,Power_Demand,irradiation./1000,CO2,Taa, wind_vel, ghi,ground_temp]; % in kW, kW/m^2, gCO2/kWh, degC;

% average to new time resolution (dt)
for i=1:floor(length(Power_Demand)/dt)
        data_r(i,:)=mean(data(dt*(i-1)+1:dt*i,:),1);
end   

%% arrays for the optimization
SH_load=data_r(:,1)';                 % kW
DHW_load=data_r(:,2)';                % kW

SH_load( SH_load < 0 ) = 0;
SH_load(isnan(SH_load)) = 0;
DHW_load( DHW_load < 0 ) = 0;
DHW_load(isnan(DHW_load)) = 0;

Power_load=data_r(:,3)';                % kW
pv_irradiation=data_r(:,4)';
CO2_intensity=data_r(:,5)'./1000;       % rescale CO2 intesity to kg/kWh
Ta=data_r(:,6)';                        % degC
V_wind = data_r(:,7)'; 
ghi = data_r(:,8)'; 
ground_T=data_r(:,9)';
%% energy system lifetime
inv_years_TCS=50;                    % lifetime TCS (years)
inv_years_HP=20;                     % lifetime  HP (years)
inv_years_PV=35;                     % lifetime  PV (years)
elec_cost=0.237/1000;                % price of electricity (kEUR/kWh)
CO2_cost=0.5;                        % price of CO2 emissions (EUR/tCO2) 
%% COSTS in kEUR
hp_capital=0.576/inv_years_HP;         % capital cost TCS heat pump (kEUR/kW)
hp_half_capital=1.0/2/inv_years_HP;    % capital cost TCS heat pump (kEUR/kW) for CO2 HP
pv_capital=0.2232/inv_years_PV;        % capital cost PV EUR/m^2 --- 223.2 EUR/m2

%% PV generation
S_pv= 45 ;  % m2
eta_ref = 0.21;
beta_ref = 0.35; 
T_ref = 25;
T_noct = 41; 
ghi_noct = 800; % w/m2
P_pv = S_pv*pv_irradiation*eta_ref.*(1-beta_ref/100.*(Ta + (9.5./(5.7+3.8.*V_wind)).*(T_noct-Ta).*ghi./ghi_noct -T_ref));

%% Thermal storage TCS
Vmax = 15;                      % upper bounds of TCS, m3
rho_lye_50 = 1523;              % lye density at 20degree, 50 wt%, kg/m3
rho_lye_30 = 1325;              % lye density at 20degree, 30 wt%, kg/m3
T_storage_max=90;               % TCS max temperature (degC)   
T_storage_min=0;                % TCS min temperature (degC)   
Tret = 25;                      % return temperature of space heating (degC) 
H_D = 0.5;                      % height to diameter
h_lye_50 = 1795;                % kJ/kg solution
hv = 2453.5;                    % vaporization enthalpy of water kJ/kg H2O
%%
A = 8.07131;
B = 1730.63;
C = 233.426;
P_vapor = (10.^(A - B ./ (C + ground_T(1:end)))) * 133.322 / 1000; % kPa
%%
aa1 = -735.93632;   % Antoine equation coefficients at ground source temperature and 50 wt% NaOH
aa2 = 16.191978;
aa3 = -207.46106;
Tab_max = (aa1 + aa3 .* log(P_vapor(1:end))) ./ (log(P_vapor(1:end)) - aa2);
%%
X_lye_ex = zeros(1,Horizon);
h_lye_ab = zeros(1,Horizon);

for t = 1:Horizon
    X_lye_ex(t) = TCS_PTC(Tret, P_vapor(t));
    X_lye_ex(t) = max(30, X_lye_ex(t));
    h_lye_ab(t) = ( ...
        (TCS_h(50) + TCS_h(100 - X_lye_ex(t))) / 2 + hv ) ...
        * (50 / X_lye_ex(t) - 1);   % unit kJ/kg solution
end

%% System constraints 
hp_cap_max_SH_air= max(SH_load);      % TCS heat pump capacity limit SH_air/SH_charge (kW)
hp_cap_max_DHW_air = max(DHW_load);   % TCS heat pump capacity limit DHW_air (kW)

%% yalmip variables declaration

% node 3 SH_air HP
hp_in_SH_air=sdpvar(1,Horizon);   % electricity input to heat pump
hp_out_SH_air=sdpvar(1,Horizon);  % heat output from heat pump
% node 10 SH_ch HP
hp_in_SH_ch=sdpvar(1,Horizon); 
hp_out_SH_ch=sdpvar(1,Horizon);

% node 8 DHW_air HP
hp_in_DHW_air=sdpvar(1,Horizon);
hp_out_DHW_air=sdpvar(1,Horizon);
% bypass discharge SH
Pth_direct_SH=sdpvar(1,Horizon);

T_store=sdpvar(1,Horizon+1); % TCS temp
V_tcs=sdpvar(1,1);           % volume of TCS
eps=sdpvar(1,Horizon+1);     % volume fraction of high concentration lye
phi=sdpvar(1,Horizon+1);     % assisting variable for linearization

cost_TCS=sdpvar(1,1);
hp_cost_SH_air=sdpvar(1,1);
hp_cost_SH_ch=sdpvar(1,1);
hp_cost_DHW_air=sdpvar(1,1);

P_el_import=sdpvar(1,Horizon);

dm=binvar(1,Horizon);     % operating mode
dby_sh=binvar(1,Horizon); % bypass option for TCS direct discharge to SH

DT1 = 0; % charging
DT2 = 0; % discharging

% capacity variables
hp_cap_SH_air=sdpvar(1,1);
hp_cap_SH_ch=sdpvar(1,1);
hp_cap_DHW_air=sdpvar(1,1);

fx=sdpvar(1,1);
P=sdpvar(1,1);
%% Constraints
th_con=[T_store>=T_storage_min, T_store<=T_storage_max, eps>=0, eps<=1, phi>=0,phi<=V_tcs,phi<=Vmax,eps(end)==eps(1),phi(end)==phi(1),...
          phi(1:end)==eps(1:end).*V_tcs,... 
          V_tcs>=0, V_tcs<=Vmax,...
          cost_TCS>=0, cost_TCS<=35, cost_TCS==(8/1.5 * 14167 + 8/1.5 * 1.1 * 5000)*V_tcs/1000/inv_years_TCS,... % k€/y
          Pth_direct_SH>=0,Pth_direct_SH<=max(SH_load), Pth_direct_SH<=5.33*V_tcs]; 
%% electricity exchange
el_ex_con = [P_el_import>=0,P_el_import<=30];

%% space heating heat pumps
hp_con_SH_air=[hp_cap_SH_air>=0, hp_cap_SH_air<=hp_cap_max_SH_air, hp_out_SH_air>=0, hp_out_SH_air<=hp_cap_SH_air, hp_out_SH_air<=hp_cap_max_SH_air, hp_in_SH_air>=0,hp_in_SH_air<=hp_cap_SH_air, hp_in_SH_air<=hp_cap_max_SH_air,...
     hp_cost_SH_air>=0, hp_cost_SH_air<=hp_cap_max_SH_air*hp_half_capital, hp_cost_SH_air==hp_cap_SH_air*hp_half_capital, hp_in_SH_air==hp_out_SH_air.*(c0+ c1*(Ts_sh-(Ta-DT2)))];

hp_con_SH_ch=[hp_cap_SH_ch>=0, hp_cap_SH_ch<=hp_cap_max_SH_air, hp_out_SH_ch>=0, hp_out_SH_ch<=hp_cap_SH_ch, hp_out_SH_ch<=hp_cap_max_SH_air, hp_in_SH_ch>=0, hp_in_SH_ch<=hp_cap_SH_ch, hp_in_SH_ch<=hp_cap_max_SH_air,...
      hp_cost_SH_ch>=0, hp_cost_SH_ch<=hp_cap_max_SH_air*hp_half_capital, hp_cost_SH_ch==hp_cap_SH_ch*hp_half_capital,...
    hp_in_SH_ch==hp_out_SH_ch.*(cc0+ cc1*(90+DT1-Ta(1:end))),...
    hp_out_SH_ch<=8*V_tcs];
     
hp_con_SH_air_ch =[hp_cap_SH_air==hp_cap_SH_ch, hp_out_SH_air + hp_out_SH_ch>=0,hp_out_SH_air + hp_out_SH_ch <= hp_cap_SH_air, hp_out_SH_air + hp_out_SH_ch<=hp_cap_max_SH_air]; % constraints of combine SH_air and SH_ch as one HP

%% DHW heat pump air
hp_con_DHW_air=[hp_cap_DHW_air>=0, hp_cap_DHW_air<=hp_cap_max_DHW_air, hp_out_DHW_air>=0, hp_out_DHW_air<=hp_cap_DHW_air, hp_out_DHW_air<=hp_cap_max_DHW_air, hp_in_DHW_air>=0,hp_in_DHW_air<=hp_cap_DHW_air, hp_in_DHW_air<=hp_cap_max_DHW_air,...
     hp_cost_DHW_air>=0, hp_cost_DHW_air<=hp_cap_max_DHW_air*hp_capital, hp_cost_DHW_air==hp_cap_DHW_air*hp_capital, hp_in_DHW_air==hp_out_DHW_air.*(c0+ c1*(Ts_dhw-(Ta-DT2)))];

%% thermal dynamics of TCS
th_speed=[(rho_lye_50*(dm(1:end)*h_lye_50+(1-dm(1:end)).*h_lye_ab(1:end)))/3600/dt.*(phi(2:end)-phi(1:end-1))-(hp_out_SH_ch(1:end)- Pth_direct_SH(1:end))==0,...
    Pth_direct_SH(1:end)<=(1-dm(1:end))*max(SH_load),...
    hp_out_SH_ch(1:end)<=dm(1:end)*max(SH_load)];

constraints_var = [];
for kk=1:Horizon
    constraints_var = [constraints_var, ...
    implies(dm(kk),T_store(kk)-90==0),...
    implies(1-dm(kk),[T_store(kk)<=40+ground_T(kk), T_store(kk)-Tab_max(kk)==0]),...
    implies(T_store(kk)>=Ts_sh,dby_sh(kk)),...
    implies(T_store(kk)<=Ts_sh,1-dby_sh(kk)),...
    implies(1-dby_sh(kk),Pth_direct_SH(kk)==0)
    ];
end    

%% energy  balance electricity
el_con=P_pv(1:Horizon) + P_el_import(1:Horizon) >= Power_load(1:Horizon)+...
       hp_in_SH_air(1:Horizon)+hp_in_SH_ch(1:Horizon)+...
       hp_in_DHW_air(1:Horizon);

%% Collect all constraints

% energy balance heating
heat_con_SH = hp_out_SH_air(1:Horizon) + Pth_direct_SH(1:Horizon) == SH_load(1:Horizon);
heat_con_DHW = hp_out_DHW_air(1:Horizon) == DHW_load(1:Horizon);
   
%% social acceptance constraint 
beta0= 0;              % intercept
beta1= -0.012038;      % att2_investmentcost_sfh  # in kCHF
beta2= -0.0007413;     % att3_energybill_sfh change CHF/y
beta3=  0.011612;      % att4_selfsufficiency_sfh
beta4= -0.00025756;    % att5_size_sfh
beta5= -0.022865;      % att6_envimpact_sfh
beta6=  0.36161;       % att1_material_salt_binary
beta7=  0.23993;       % att1_material_wax_binary
beta8=  0.70018;       % att1_material_water_binary
beta9=  0.039666;      % att1_material_chemical_binary
beta10= -0.32835;      % att1_material_ice_binary
beta11= -0.39634;      % att7_only_heating_binary (single use)
beta12= 0.58309;       % new att: att8_position_below_ground binary

energybill_ref = 541.71; % CHF/y, fixed PV, no storage
el_ref=3218.69;          % kWh/year, no PV, no storage
el_imported_elec=257.87; % kWh, fixed PV, no storage

social_con=[fx>=-100, fx<=100, P>=-10, P<=10,...
            fx==beta0+beta1*cost_TCS*inv_years_TCS+beta2*(sum(P_el_import)*dt*elec_cost*1000-energybill_ref) + ...
            beta3*((el_ref-sum(P_el_import)*dt+el_imported_elec)/el_ref*100) + ...
            beta4*V_tcs+...
            beta5*30+beta6*0+beta7*0+beta8*0+beta9*1+ beta10*0+ ...
            beta11*0+beta12*0, ... 
            P==logistic(fx)];
%%
constraints=[social_con,th_con,th_speed, el_ex_con, hp_con_SH_air, hp_con_SH_ch, hp_con_SH_air_ch, hp_con_DHW_air,el_con,heat_con_SH,heat_con_DHW,constraints_var];

%% objective function

for alpha=0:0.1:1+0.01
    if alpha==0
        alpha=0.001;
    end
for beta=0:0.1:1-alpha+0.01
    if beta==1  
        beta=0.999;
    end
    gamma=1-alpha-beta;
    if gamma<=0.05
        gamma=0;
    end
    disp('alpha: '+string(alpha));
    disp('beta: '+string(beta));
    disp('gamma: '+string(gamma));
%%
objective= alpha/100/10*4*1000*(hp_cost_DHW_air+hp_cost_SH_ch+hp_cost_SH_air+ cost_TCS + ...  % CAPEX
           sum(P_el_import)*dt*elec_cost) + ...             % OPEX
           beta/10*sum(CO2_intensity.*P_el_import)*dt -...  % CO2
           gamma*(1/10*P*100-10);                           % acceptance

%% Start the optimization
ops=sdpsettings('solver','gurobi','verbose',1,'showprogress',0, 'savesolveroutput',1,'gurobi.TimeLimit',3600, ...
                'gurobi.MIPGap',0.02,'gurobi.NonConvex',2, 'gurobi.MIPFocus',1,'gurobi.FuncNonlinear',0);

diagnostics = optimize(constraints,objective,ops);
solver_out = diagnostics.solveroutput;
x0 = solver_out.result.x;
%% V_TCS
V_TCS= value(V_tcs);
disp('V_TCS: '+string(V_TCS) + ' m3');
%% SCOP
COP_SH_air=sum(value(hp_out_SH_air))/sum(value(hp_in_SH_air));
disp('COP_SH_air: '+ string(COP_SH_air));
COP_SH_ch=sum(value(hp_out_SH_ch))/sum(value(hp_in_SH_ch));
disp('COP_SH_ch: '+ string(COP_SH_ch));
COP_DHW_air=sum(value(hp_out_DHW_air))/sum(value(hp_in_DHW_air));
disp('COP_DHW_air: '+ string(COP_DHW_air));

%% extract values
SH_Charge = value(hp_out_SH_ch)';
SH_Discharge_Direct = value(Pth_direct_SH)';
DHW_air =value(hp_out_DHW_air)';
SH_air =value(hp_out_SH_air)';
Tst=value(T_store)';
eps_st=value(eps(1:end-1))';
phi_st=value(phi(1:end-1))';
%% save all the optimal values
vars = {hp_in_SH_air, hp_out_SH_air, hp_in_SH_ch,hp_out_SH_ch,...
    hp_in_DHW_air,hp_out_DHW_air,Pth_direct_SH,T_store,eps,phi...
    cost_TCS,hp_cost_SH_air,hp_cost_SH_ch,hp_cost_DHW_air,...
    P_el_import,V_tcs,dm,dby_sh,hp_cap_SH_air,...
    hp_cap_SH_ch,hp_cap_DHW_air,fx,P,objective}; % add all your sdpvars here
names = {'hp_in_SH_air', 'hp_out_SH_air', 'hp_in_SH_ch','hp_out_SH_ch',...
    'hp_in_DHW_air','hp_out_DHW_air','Pth_direct_SH','T_store','eps','phi'...
    'cost_TCS','hp_cost_SH_air','hp_cost_SH_ch','hp_cost_DHW_air',...
    'P_el_import','V_tcs','dm','dby_sh','hp_cap_SH_air',...
    'hp_cap_SH_ch','hp_cap_DHW_air','fx','P','objective'}; % names for saving

S = struct();
for i = 1:numel(vars)
    S.(names{i}) = value(vars{i});
end
%% add KPI calculations
S.('V_TCS')= V_TCS;
S.('runtime')=solver_out.result.runtime;
S.('MipGap')= solver_out.result.mipgap;
S.('co2_emission') = sum(CO2_intensity.*value(P_el_import))*dt; % kg
S.('cost')= value(hp_cost_DHW_air)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(cost_TCS) + ...  % CAPEX kCHF, PV cost not included
              sum(value(P_el_import))*dt*elec_cost;
S.('selfsuff')= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;
%%
filename =  ['output\results_',num2str(alpha*10), '_',num2str(beta*10), '_', num2str(gamma*10) ,'_optimal_solution.mat'];
save(filename, '-struct', 'S');
end
end
%% KPIs calculation
co2_emission = sum(CO2_intensity.*value(P_el_import))*dt; % kg
cost = value(hp_cost_DHW_air)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(cost_TCS) + ...  % CAPEX, PV cost not included
              sum(value(P_el_import))*dt*elec_cost;
selfsuff= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;

%% calculate daily average data
dd=3;   % time resolution in day
TT_r=[SH_Charge,SH_Discharge_Direct,SH_air,DHW_air, P_pv', eps_st];
for i=1:floor(length(SH_Charge)/dd)
       TT(i,:)=mean(TT_r(dd*(i-1)+1:dd*i,:),1);
end  

%% plot for optimal operation
figure('Position', [100 100 450 500]);

tiledlayout(2,1);

ax1=nexttile;

    a1 = area(-[TT(:,1)]);
    a1(1).FaceColor = [0.8500, 0.5, 0.5];

    hold on 
    a2 = area( [TT(:,2),TT(:,3), TT(:,4)]);
    a2(1).FaceColor = [0, 1, 0];
    a2(2).FaceColor = [0.8500, 0.3250, 0.0980];
    a2(3).FaceColor = [0.9290, 0.6940, 0.1250];
	
    ylabel('Heat (kW)');
    ylim([-6 6]);
    yticks(-6:2:6)

    yyaxis right
    grid on
    plot(TT(:,6),'-','LineWidth',2,'Color','k')
    ylabel('eps');
    ylim([0 1]);
    xlim([1,365]);

legend('SH - charge', 'SH - discharge - direct','SH - air','DHW - air','eps','NumColumns',4,'Location','southoutside')

ax2=nexttile;
    a3 = area([TT(:,5)]);
    a3(1).FaceColor = [0, 1, 0];

    ylabel('PV (kW)');
    gca.FontSize=11;

    xlabel('Time (day of the year)')
    legend('PV','NumColumns',3,'Location','southoutside')
    xlim([1,365]);
    grid on

    linkaxes([ax1 ax2],'x')

%% additional plot 
figure
tiledlayout(3,1);
ax1=nexttile;
yyaxis left
scatter(1:numel(Tst), Tst, 12, 'b', 'filled')
hold on
plot(Tab_max, 'k', 'LineWidth', 1.5)
ylabel('T', 'Color', 'k')
ylim([0 100]);
yticks(0:20:100)
yyaxis right
plot(ground_T, '-r', 'LineWidth', 1.5)
ylabel('Ground_Temp', 'Color', 'r')
ylim([0 20]);
yticks(0:5:20)
xlim([1,1095]);
grid on

ax2=nexttile;
plot(eps_st*100, '-r', 'LineWidth', 1.5)
ylabel('eps', 'Color', 'r')
ylim([0 100]);
yticks(0:20:100)
xlim([1,1095]);
grid on

ax3=nexttile;
yyaxis left
plot(X_lye_ex, '-b', 'LineWidth', 1.5)
ylabel('X\_lye\_ex', 'Color', 'b')
ylim([0 50]);
yticks(0:10:50)

yyaxis right
plot(h_lye_ab, '-r', 'LineWidth', 1.5)
ylabel('h\_lye\_ab', 'Color', 'r')
ylim([800 1800]);
yticks(800:200:1800)
xlim([1,1095]);
grid on


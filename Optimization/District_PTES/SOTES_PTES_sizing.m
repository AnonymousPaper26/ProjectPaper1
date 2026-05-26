close all;
clear all;

%% load data
import_SOTES_data_dub;

%% input data
Ts_sh        = 35;      % space heating supply temperature (C)
Ts_dhw       = 55;      % domestic hot water supply temperature (C)
Ts_cool      = 6;       % cooling demand supply temperature (C) 

c0 = 0.046466474;
c1 = 0.007710169;
%% Data import
irradiation=data_all.Irrad;        % solar radiation
SH_Demand=data_all.heat_load;      % space heating
DHW_Demand=data_all.heat_load_dhw; % domestic hot water
Cool_Demand=data_all.cool_load;    % cooling
Power_Demand=data_all.elec_load;   % electricity
CO2 = data_all.CO2_intensity;      % CO2 intensity of electricity.
Taa  = data_all.air_temp;          % air temperature.
wind_vel =data_all.wind_vel;       % wind velocity
ghi = data_all.ghi;
ground_temp =data_all.ground_temp;

%% resample data
dt=8;   % time resolution in hours
dd=3;
% Optimization horizon
Horizon=floor(8760/dt); % hours
data=[SH_Demand,DHW_Demand,Cool_Demand,Power_Demand,1/1000*irradiation,CO2,Taa, wind_vel, ghi, ground_temp]; % in kW, kW/m^2, gCO2/kWh, degC;

% average to new time resolution (dt)
for i=1:floor(length(Power_Demand)/dt)
        data_r(i,:)=mean(data(dt*(i-1)+1:dt*i,:),1);
end   

%% arrays for the optimization
SH_load=data_r(:,1)';                 % kW
DHW_load=data_r(:,2)';                % kW
Cool_load=data_r(:,3)';              % kW

SH_load( SH_load < 0 ) = 0;
DHW_load( DHW_load < 0 ) = 0;
Cool_load( Cool_load < 0 ) = 0;

Power_load=data_r(:,4)';             % kW
pv_irradiation=data_r(:,5)';
CO2_intensity=data_r(:,6)'./1000;    % rescale CO2 intesity to kg/kWh
Ta=data_r(:,7)';                     % degC
V_wind = data_r(:,8)'; 
ghi = data_r(:,9)'; 
ground_T=data_r(:,10)';

%% energy system lifetime
inv_years_PTES=50;                  % lifetime BTES (years)
inv_years_HP=20;                    % lifetime  HP (years)
inv_years_PV=35;                    % lifetime  PV (years)
elec_cost=0.237/1000;               % price of electricity (kEUR/kWh) 
CO2_cost=0.5;                       % price of CO2 emissions (EUR/tCO2) 
%% COSTS in kEUR
hp_capital=0.576/inv_years_HP;         % capital cost BTES heat pump (kEUR/kW)
hp_half_capital=0.576/2/inv_years_HP;  % capital cost BTES heat pump (kEUR/kW)
chill_capital=0.576/inv_years_HP;      % capital cost BTES chiller (kEUR/kW)
pv_capital=0.2232/inv_years_PV;        % capital cost PV EUR/m^2 --- 223.2 EUR/m2

%% PV generation
S_pv= 4258 ;  % m2
eta_ref = 0.21;
beta_ref = 0.35; 
T_ref = 25;
T_noct = 41; 
ghi_noct = 800; % w/m2
P_pv = S_pv*pv_irradiation*eta_ref.*(1-beta_ref/100.*(Ta + (9.5./(5.7+3.8.*V_wind)).*(T_noct-Ta).*ghi./ghi_noct -T_ref));

%% Thermal storage PTES
sizing_options=[5, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 36, 38, 40, 45, 50]*1000; %% sizing scales of PTES    
V= sizing_options;

rho_water = 980;                      % water density kg/m3
cp_water  = 4.186;                    % specific heat kJ/(kg*K)
h_top    = 0.19/1000;                 % heat loss coefficient of top surface kW/(m2*K)
h_side    = 0.16/1000;                % heat loss coefficient of side surface kW/(m2*K)
h_bottom    = 0.21/1000;              % heat loss coefficient of bottom surface kW/(m2*K)

H_D = 16/90;                          % height to top edg length
alpha_ptes = 26.6;                    % angle in degree
beta_ptes = 90-26.6;
tan_alpha_ptes = tan(alpha_ptes/180*pi);

D_top=zeros(1,length(sizing_options));
d_bottom=zeros(1,length(sizing_options));
S_top=zeros(1,length(sizing_options));
S_bottom=zeros(1,length(sizing_options));
S_lat=zeros(1,length(sizing_options));

UA  =zeros(1,length(sizing_options));
cost_PTES_a=zeros(1,length(sizing_options));

%% calculation of properties in each configuration
H = PTES_H(V, alpha_ptes, H_D);
for i=1:length(sizing_options)
    D_top(i) = H(i)/H_D;
    d_bottom(i) = D_top(i)-2*(H(i)/tan_alpha_ptes);
    S_top(i)= D_top(i)^2;
    S_bottom(i)=d_bottom(i)^2;
    S_lat(i)=4*0.5*(D_top(i)+d_bottom(i))*(H(i)/sind(alpha_ptes));
    UA(i)   = 1.56*V(i);       % kW/K  % for heat exchanger 
end

for i=1:length(sizing_options)
    cost_PTES_a(i)= (1.84*1e6 + 42*V(i))/1000/inv_years_PTES; % k€/y
end

%% System constraints 
T_storage_min=35;                   % PTES min temperature (degC)        
T_storage_max=64.8;                 % PTES max temperature (degC)     
T2 =25;                             % PTES bottom layer temperature

hp_cap_max_SH_air=1.3*(max(SH_load)+max(DHW_load));   % PTES heat pump capacity limit SH_air/SH_charge (kW)
hp_cap_max_SH_dis = max(SH_load);
hp_cap_max_DHW_dis = max(DHW_load);
hp_cap_max_DHW_air = max(DHW_load);
chill_cap_max=max(Cool_load);       % PTES chiller capacity limit (kW)

%% yalmip variables declaration

% node 3 SH_air HP
hp_in_SH_air=sdpvar(1,Horizon);   % electricity input to heat pump
hp_out_SH_air=sdpvar(1,Horizon);  % heat output from heat pump
% node 13 SH_ch HP
hp_in_SH_ch=sdpvar(1,Horizon); 
hp_out_SH_ch=sdpvar(1,Horizon);

% node 7 DHW_dis HP
hp_in_DHW_dis=sdpvar(1,Horizon);
hp_out_DHW_dis=sdpvar(1,Horizon);
% node 10 DHW_air HP
hp_in_DHW_air=sdpvar(1,Horizon);
hp_out_DHW_air=sdpvar(1,Horizon);
% bypass discharge SH & DHW
Pth_direct_SH=sdpvar(1,Horizon);
Pth_direct_DHW=sdpvar(1,Horizon);

T_store=sdpvar(1,1); % top layer temp of PTES
eps=sdpvar(1,Horizon+1); % volume fraction of top layer
phi=sdpvar(1,Horizon+1); % assisting variable for linearization

% node 12 cooling_air chiller
chill_in_air=sdpvar(1,Horizon);
chill_out_air=sdpvar(1,Horizon);
% node 11 cooling_storage chiller
chill_in_ch=sdpvar(1,Horizon);
chill_out_ch=sdpvar(1,Horizon);

cost_PTES=sdpvar(1,1);
hp_cost_SH_air=sdpvar(1,1);
hp_cost_SH_ch=sdpvar(1,1);
hp_cost_DHW_dis=sdpvar(1,1);
hp_cost_DHW_air=sdpvar(1,1);
chill_cost_air=sdpvar(1,1);
chill_cost_ch=sdpvar(1,1);

P_el_import=sdpvar(1,Horizon);
d=binvar(1,length(sizing_options));
dn=binvar(1,1);

dby_dhw=binvar(1,1); % bypass option for PTES direct dischargeto DHW

DTc = 10;
DTd = 10;
DT1 = 0; % charging
DT2 = 0; % discharging

% capacity variables
hp_cap_SH_air=sdpvar(1,1);
hp_cap_SH_ch=sdpvar(1,1);
hp_cap_DHW_dis=sdpvar(1,1);
hp_cap_DHW_air=sdpvar(1,1);
chill_cap_air=sdpvar(1,1);
chill_cap_ch=sdpvar(1,1);

fx=sdpvar(1,1);
P=sdpvar(1,1);
%% Constraints
th_con=[T_store>=T_storage_min, T_store<=T_storage_max, eps>=0, eps<=1, phi>=0,phi<=T_storage_max,eps(end)==eps(1),phi(end)==phi(1),...
          phi(1:end)==eps(1:end).*T_store,... 
          cost_PTES>=0,cost_PTES<=(max(cost_PTES_a)*1.2), Pth_direct_SH>=0,Pth_direct_SH<=max(SH_load),Pth_direct_DHW>=0,Pth_direct_DHW<=max(DHW_load)];

%% electricity exchange
el_ex_con = [P_el_import>=0,P_el_import<=500];

%% cooling chillers
chill_air_con=[chill_cap_air>=0, chill_cap_air<=chill_cap_max,  chill_out_air>=0, chill_out_air<=2*chill_cap_max, chill_out_air<=2*chill_cap_air, (chill_out_air-chill_in_air)<=chill_cap_air, chill_in_air>=0, chill_in_air<=chill_cap_air, chill_in_air<=chill_cap_max, chill_cost_air>=0, chill_cost_air<=chill_cap_max*chill_capital, chill_cost_air==chill_cap_air*chill_capital, chill_in_air==chill_out_air.*(c0+c1*(Ta-(Ts_cool-DT2)))];
chill_ch_con=[chill_cap_ch>=0, chill_cap_ch<=chill_cap_max, chill_out_ch>=0, chill_out_ch<=2*chill_cap_max, chill_out_ch<=2*chill_cap_ch, (chill_out_ch-chill_in_ch)<=chill_cap_ch, chill_in_ch>=0, chill_in_ch<=chill_cap_ch, chill_in_ch<=chill_cap_max, chill_cost_ch>=0, chill_cost_ch<=chill_cap_max*chill_capital, chill_cost_ch==chill_cap_ch*chill_capital, chill_in_ch==chill_out_ch.*(c0+ c1*((T_store+DT1)-Ts_cool))];

%% space heating heat pumps
hp_con_SH_air=[hp_cap_SH_air>=0, hp_cap_SH_air<=hp_cap_max_SH_air, hp_out_SH_air>=0, hp_out_SH_air<=hp_cap_SH_air, hp_out_SH_air<=hp_cap_max_SH_air, hp_in_SH_air>=0,hp_in_SH_air<=hp_cap_SH_air, hp_in_SH_air<=hp_cap_max_SH_air,...
     hp_cost_SH_air>=0, hp_cost_SH_air<=hp_cap_max_SH_air*hp_half_capital, hp_cost_SH_air==hp_cap_SH_air*hp_half_capital, hp_in_SH_air==hp_out_SH_air.*(c0+ c1*(Ts_sh-(Ta-DT2)))];

hp_con_SH_ch=[hp_cap_SH_ch>=0, hp_cap_SH_ch<=hp_cap_max_SH_air, hp_out_SH_ch>=0, hp_out_SH_ch<=hp_cap_SH_ch, hp_out_SH_ch<=hp_cap_max_SH_air, hp_in_SH_ch>=0, hp_in_SH_ch<=hp_cap_SH_ch, hp_in_SH_ch<=hp_cap_max_SH_air,...
      hp_cost_SH_ch>=0, hp_cost_SH_ch<=hp_cap_max_SH_air*hp_half_capital, hp_cost_SH_ch==hp_cap_SH_ch*hp_half_capital,...
    hp_in_SH_ch==hp_out_SH_ch.*(c0+ c1*(T_store+DT1-Ta(1:end)));];
                
hp_con_SH_air_ch =[hp_cap_SH_air==hp_cap_SH_ch, hp_out_SH_air + hp_out_SH_ch>=0,hp_out_SH_air + hp_out_SH_ch <= hp_cap_SH_air, hp_out_SH_air + hp_out_SH_ch<=hp_cap_max_SH_air]; % constraints of combine SH_air and SH_ch as one HP

%% DHW heat pumps
hp_con_DHW_dis=[hp_cap_DHW_dis>=0, hp_cap_DHW_dis<=hp_cap_max_DHW_dis, hp_out_DHW_dis>=0, hp_out_DHW_dis<=hp_cap_DHW_dis, hp_out_DHW_dis<=hp_cap_max_DHW_dis, hp_in_DHW_dis>=0,hp_in_DHW_dis<=hp_cap_DHW_dis, hp_in_DHW_dis<=hp_cap_max_DHW_dis, ...
    hp_out_DHW_dis-hp_in_DHW_dis>=0,hp_out_DHW_dis-hp_in_DHW_dis<=hp_cap_DHW_dis,hp_out_DHW_dis-hp_in_DHW_dis<=hp_cap_max_DHW_dis,...
     hp_cost_DHW_dis>=0, hp_cost_DHW_dis<=hp_cap_max_DHW_dis*hp_capital, hp_cost_DHW_dis==hp_cap_DHW_dis*hp_capital, hp_in_DHW_dis==hp_out_DHW_dis.*(c0+ c1*(Ts_dhw-(T_store-DT2)))];
hp_con_DHW_air=[hp_cap_DHW_air>=0, hp_cap_DHW_air<=hp_cap_max_DHW_air, hp_out_DHW_air>=0, hp_out_DHW_air<=hp_cap_DHW_air, hp_out_DHW_air<=hp_cap_max_DHW_air, hp_in_DHW_air>=0,hp_in_DHW_air<=hp_cap_DHW_air, hp_in_DHW_air<=hp_cap_max_DHW_air,...
     hp_cost_DHW_air>=0, hp_cost_DHW_air<=hp_cap_max_DHW_air*hp_capital, hp_cost_DHW_air==hp_cap_DHW_air*hp_capital, hp_in_DHW_air==hp_out_DHW_air.*(c0+ c1*(Ts_dhw-(Ta-DT2)))];

%% PTES thermal dynamics
th_speed1=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(1))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(1)*h_top*(T_store-Ta(1:end))- S_bottom(1)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(1)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(1)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(1)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(1)*DTd, ...
    cost_PTES==cost_PTES_a(1)];
th_speed2=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(2))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(2)*h_top*(T_store-Ta(1:end))- S_bottom(2)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(2)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(2)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(2)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(2)*DTd, ...
    cost_PTES==cost_PTES_a(2)];
th_speed3=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(3))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(3)*h_top*(T_store-Ta(1:end))- S_bottom(3)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(3)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(3)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(3)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(3)*DTd, ...
    cost_PTES==cost_PTES_a(3)];
th_speed4=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(4))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(4)*h_top*(T_store-Ta(1:end))- S_bottom(4)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(4)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(4)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(4)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(4)*DTd, ...
    cost_PTES==cost_PTES_a(4)];
th_speed5=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(5))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(5)*h_top*(T_store-Ta(1:end))- S_bottom(5)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(5)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(5)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(5)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(5)*DTd, ...
    cost_PTES==cost_PTES_a(5)];
th_speed6=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(6))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(6)*h_top*(T_store-Ta(1:end))- S_bottom(6)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(6)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(6)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(6)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(6)*DTd, ...
    cost_PTES==cost_PTES_a(6)];
th_speed7=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(7))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(7)*h_top*(T_store-Ta(1:end))- S_bottom(7)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(7)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(7)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(7)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(7)*DTd, ...
    cost_PTES==cost_PTES_a(7)];
th_speed8=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(8))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(8)*h_top*(T_store-Ta(1:end))- S_bottom(8)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(8)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(8)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(8)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(8)*DTd, ...
    cost_PTES==cost_PTES_a(8)];
th_speed9=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(9))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(9)*h_top*(T_store-Ta(1:end))- S_bottom(9)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(9)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(9)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(9)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(9)*DTd, ...
    cost_PTES==cost_PTES_a(9)];
th_speed10=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(10))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(10)*h_top*(T_store-Ta(1:end))- S_bottom(10)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(10)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(10)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(10)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(10)*DTd, ...
    cost_PTES==cost_PTES_a(10)];
th_speed11=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(11))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(11)*h_top*(T_store-Ta(1:end))- S_bottom(11)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(11)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(11)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(11)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(11)*DTd, ...
    cost_PTES==cost_PTES_a(11)];
th_speed12=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(12))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(12)*h_top*(T_store-Ta(1:end))- S_bottom(12)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(12)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(12)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(12)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(12)*DTd, ...
    cost_PTES==cost_PTES_a(12)];
th_speed13=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(13))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(13)*h_top*(T_store-Ta(1:end))- S_bottom(13)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(13)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(13)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(13)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(13)*DTd, ...
    cost_PTES==cost_PTES_a(13)];
th_speed14=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(14))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(14)*h_top*(T_store-Ta(1:end))- S_bottom(14)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(14)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(14)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(14)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(14)*DTd, ...
    cost_PTES==cost_PTES_a(14)];
th_speed15=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(15))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(15)*h_top*(T_store-Ta(1:end))- S_bottom(15)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(15)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(15)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(15)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(15)*DTd, ...
    cost_PTES==cost_PTES_a(15)];
th_speed16=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(16))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(16)*h_top*(T_store-Ta(1:end))- S_bottom(16)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(16)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(16)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(16)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(16)*DTd, ...
    cost_PTES==cost_PTES_a(16)];
th_speed17=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(17))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(17)*h_top*(T_store-Ta(1:end))- S_bottom(17)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(17)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(17)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(17)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(17)*DTd, ...
    cost_PTES==cost_PTES_a(17)];
th_speed18=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(18))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(18)*h_top*(T_store-Ta(1:end))- S_bottom(18)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(18)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(18)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(18)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(18)*DTd, ...
    cost_PTES==cost_PTES_a(18)];
th_speed19=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(19))*(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)-(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))- ...
    S_top(19)*h_top*(T_store-Ta(1:end))- S_bottom(19)*h_bottom*(T2-ground_T(1:end))-...
    S_lat(19)*h_side*(phi(1:end-1)-ground_T(1:end).*eps(1:end-1))-S_lat(19)*h_side*(1-eps(1:end-1)).*(T2-ground_T(1:end)))==0,...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(19)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=UA(19)*DTd, ...
    cost_PTES==cost_PTES_a(19)];

%%
th_speedn=[T_store==T_storage_min,eps(2:end)==eps(1:end-1),eps(1)==0, phi(2:end)==phi(1:end-1),phi(1)==0,hp_out_SH_ch(1:end)==0, hp_in_SH_ch(1:end)==0,chill_out_ch(1:end)==0,chill_in_ch(1:end)==0,...
    hp_out_DHW_dis(1:end)==0,hp_in_DHW_dis(1:end)==0, Pth_direct_SH(1:end)==0, Pth_direct_DHW(1:end)==0, hp_cap_DHW_dis==0,chill_cap_ch==0,dby_dhw==0, cost_PTES==0];
 
th_con_store_bool=[sum(d)+dn==1,...
                    implies(d(1),th_speed1),implies(d(2),th_speed2),implies(d(3),th_speed3),implies(d(4),th_speed4),implies(d(5),th_speed5),implies(dn,th_speedn),implies(d(6),th_speed6),implies(d(7),th_speed7),implies(d(8),th_speed8),...
                    implies(d(9),th_speed9),implies(d(10),th_speed10),implies(d(11),th_speed11),implies(d(12),th_speed12),implies(d(13),th_speed13),implies(d(14),th_speed14),implies(d(15),th_speed15),implies(d(16),th_speed16),implies(d(17),th_speed17),implies(d(18),th_speed18),implies(d(19),th_speed19)]; 

% energy  balance cooling
cool_con=chill_out_air(1:Horizon)- chill_in_air(1:Horizon) + chill_out_ch(1:Horizon)- chill_in_ch(1:Horizon) == Cool_load(1:Horizon);

% energy  balance electricity
el_con=P_pv(1:Horizon) + P_el_import(1:Horizon) >= Power_load(1:Horizon)+...
       hp_in_SH_air(1:Horizon)+hp_in_SH_ch(1:Horizon)+hp_in_DHW_dis(1:Horizon)+...
       hp_in_DHW_air(1:Horizon)+chill_in_ch(1:Horizon)+chill_in_air(1:Horizon);

%% Collect all constraints

% energy balance heating
heat_con_SH = hp_out_SH_air(1:Horizon) + Pth_direct_SH(1:Horizon) == SH_load(1:Horizon);
heat_con_DHW = hp_out_DHW_dis(1:Horizon) + hp_out_DHW_air(1:Horizon) + Pth_direct_DHW(1:Horizon) == DHW_load(1:Horizon);

th_con_by_bool= [implies(T_store>=Ts_dhw, dby_dhw),implies(T_store<=Ts_dhw-0.001, 1-dby_dhw),implies(dby_dhw,[hp_cap_DHW_dis==0,hp_out_DHW_dis(1:end)==0,hp_in_DHW_dis(1:end)==0]), ...
    Pth_direct_DHW(1:end)<=dby_dhw*max(DHW_load)];

%% social acceptance constraint 
beta0= 0.024837;       % intercept
beta1= 0.0047681;      % att2_ownership_district
beta2= -0.016219;      % att3_investmentcost_district  # in MCHF
beta3 = -0.0020058;    % att4_energybill_district
beta4 = 0.011729;      % att5_selfsufficiency
beta5 = -0.0022673;    % att6_size_district   # in km3
beta6 = -0.022907;     % att7_envimpact_district
beta7 = 0.21174;       % att1_material_salt_binary
beta8 = -0.15332;      % att1_material_wax_binary
beta9 = 0.076134;      % att1_material_water_binary
beta10 = -0.41877;     % att1_material_chemical_binary
beta11 = 0.033567;     % att1_material_ice_binary
beta12 = -0.40927;     % att7_only_heating_binary (single use)
beta13 = 0.17927;      % new att: position below ground
beta14 = -0.28901;     % att9_politicalprocess_binary: municipal administration (MA)
beta15 = -0.09611;     % att9_politicalprocess_binary: municipal parliament (MP)
beta16 = -0.078287;    % att9_politicalprocess_binary: the community vote (CV)
energybill_ref = 108.92; % kCHF/y
el_ref=633294.2; %kWh
el_imported_elec=64215.6;%kWh

social_con=[fx>=-10, fx<=10, P>=0, P<=1,...
            fx==beta0+beta1*70+beta2*cost_PTES*50/1000+beta3*(sum(P_el_import)*dt*elec_cost-energybill_ref)*1000/284 + ...
            beta4*((el_ref-sum(P_el_import)*dt+el_imported_elec)/el_ref*100) + beta5*(d(1)*V(1)+d(2)*V(2)+d(3)*V(3)+d(4)*V(4)+d(5)*V(5)+d(6)*V(6)+d(7)*V(7)+d(8)*V(8)+d(9)*V(9)+d(10)*V(10)+d(11)*V(11)+d(12)*V(12)+d(13)*V(13)+d(14)*V(14)+d(15)*V(15)+...
            d(16)*V(16)+d(17)*V(17)+d(18)*V(18)+d(19)*V(19))/1000+beta6*30+beta7*0+beta8*0+beta9*1+beta10*0+ ...
            beta11*0+beta12*0+beta13*1+beta14*0+beta15*0+beta16*1, ... 
            P==logistic(fx)]; 
%%
constraints=[social_con,th_con,el_ex_con,chill_air_con, chill_ch_con, hp_con_SH_air, hp_con_SH_ch, hp_con_SH_air_ch, hp_con_DHW_air,hp_con_DHW_dis,th_con_store_bool,th_con_by_bool,cool_con,el_con,heat_con_SH,heat_con_DHW];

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
objective= alpha*(chill_cost_air+chill_cost_ch+hp_cost_DHW_air+hp_cost_DHW_dis+hp_cost_SH_ch+hp_cost_SH_air+ cost_PTES + ...  % CAPEX
           sum(P_el_import)*dt*elec_cost) + ...            % OPEX
           beta/100/4*sum(CO2_intensity.*P_el_import)*dt - ... %CO2
           gamma*(P*100-90);                               % acceptance

%% Start the optimization
ops=sdpsettings('solver','gurobi','verbose',1,'showprogress',0, 'savesolveroutput',1,'gurobi.TimeLimit',7200, ...
                'gurobi.MIPGap',0.02,'gurobi.MIPFocus',1,'gurobi.NumericFocus',1, 'gurobi.FuncNonlinear',0);

diagnostics = optimize(constraints,objective,ops);
solver_out = diagnostics.solveroutput;
x0 = solver_out.result.x;
%% V_PTES
V_PTES = value(d(1)*V(1)+d(2)*V(2)+d(3)*V(3)+d(4)*V(4)+d(5)*V(5)+d(6)*V(6)+d(7)*V(7)+d(8)*V(8)+d(9)*V(9)+d(10)*V(10)+d(11)*V(11)+d(12)*V(12)+d(13)*V(13)+d(14)*V(14)+d(15)*V(15)+...
            d(16)*V(16)+d(17)*V(17)+d(18)*V(18)+d(19)*V(19)+dn*0);
disp('V_PTES: '+string(V_PTES) + ' m3');
%% SCOP
COP_SH_air=sum(value(hp_out_SH_air))/sum(value(hp_in_SH_air));
disp('COP_SH_air: '+ string(COP_SH_air));
COP_SH_ch=sum(value(hp_out_SH_ch))/sum(value(hp_in_SH_ch));
disp('COP_SH_ch: '+ string(COP_SH_ch));
COP_DHW_dis=sum(value(hp_out_DHW_dis))/sum(value(hp_in_DHW_dis));
disp('COP_DHW_dis: '+ string(COP_DHW_dis));
COP_DHW_air=sum(value(hp_out_DHW_air))/sum(value(hp_in_DHW_air));
disp('COP_DHW_air: '+ string(COP_DHW_air));
COP_chill_ch=sum(value(chill_out_ch)-value(chill_in_ch))/sum(value(chill_in_ch));
disp('COP_Chiller_ch: '+ string(COP_chill_ch));
COP_chill_air=sum(value(chill_out_air)-value(chill_in_air))/sum(value(chill_in_air));
disp('COP_Chiller_air: '+ string(COP_chill_air));

%% extract values
SH_Charge = value(hp_out_SH_ch)';
Cooling_Charge = value(chill_out_ch)';
SH_Discharge_Direct = value(Pth_direct_SH)';
DHW_Discharge_HP = value(hp_out_DHW_dis)';
DHW_air =value(hp_out_DHW_air)';
DHW_Discharge_Direct = value(Pth_direct_DHW)';
SH_air =value(hp_out_SH_air)';
Cooling_air =value(chill_out_air-chill_in_air)';
Cooling_storage=value(chill_out_ch-chill_in_ch)';
Tst=value(T_store);
eps_st=value(eps(1:end-1))';
phi_st=value(phi(1:end-1))';

%% save all the optimal values
vars = {hp_in_SH_air, hp_out_SH_air, hp_in_SH_ch,hp_out_SH_ch,hp_in_DHW_dis,...
    hp_out_DHW_dis, hp_in_DHW_air,hp_out_DHW_air,Pth_direct_SH,Pth_direct_DHW,T_store,eps,phi,...
    chill_in_air,chill_out_air,chill_in_ch,chill_out_ch,...
    cost_PTES,hp_cost_SH_air,hp_cost_SH_ch,hp_cost_DHW_dis,hp_cost_DHW_air,chill_cost_ch,chill_cost_air,...
    P_el_import,d(1),d(2),d(3),d(4),d(5),dn,d(6),d(7),d(8),d(9),d(10),d(11),d(12),d(13),d(14),d(15),d(16),d(17),d(18),d(19),dby_dhw,...
    hp_cap_SH_air,hp_cap_SH_ch,hp_cap_DHW_dis,hp_cap_DHW_air,chill_cap_air,chill_cap_ch,fx,P,objective}; % add all your sdpvars here
names = {'hp_in_SH_air', 'hp_out_SH_air', 'hp_in_SH_ch','hp_out_SH_ch','hp_in_DHW_dis',...
    'hp_out_DHW_dis', 'hp_in_DHW_air','hp_out_DHW_air','Pth_direct_SH','Pth_direct_DHW','T_store','eps','phi',...
    'chill_in_air','chill_out_air','chill_in_ch','chill_out_ch',...
    'cost_PTES','hp_cost_SH_air','hp_cost_SH_ch','hp_cost_DHW_dis','hp_cost_DHW_air','chill_cost_ch','chill_cost_air',...
    'P_el_import','d1','d2','d3','d4','d5','dn','d6','d7','d8','d9','d10','d11','d12','d13','d14','d15','d16','d17','d18','d19','dby_dhw',...
    'hp_cap_SH_air','hp_cap_SH_ch','hp_cap_DHW_dis','hp_cap_DHW_air','chill_cap_air','chill_cap_ch','fx','P','objective'}; % names for saving

S = struct();
for i = 1:numel(vars)
    S.(names{i}) = value(vars{i});
end
%% add KPI calculations
S.('V_PTES')= V_PTES;
S.('runtime')=solver_out.result.runtime;
S.('MipGap')= solver_out.result.mipgap;
S.('co2_emission') = sum(CO2_intensity.*value(P_el_import))*dt; % kg
S.('cost')= value(chill_cost_air)+value(chill_cost_ch)+value(hp_cost_DHW_air)+value(hp_cost_DHW_dis)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(cost_PTES) + ...  % CAPEX，PV cost not included
              sum(value(P_el_import))*dt*elec_cost;
S.('selfsuff')= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;
S.('eff_st')= sum(value(hp_out_DHW_dis-hp_in_DHW_dis+Pth_direct_SH+Pth_direct_DHW))/sum(value(chill_out_air-chill_in_air+chill_out_ch-chill_in_ch+hp_out_SH_ch));

%%
filename =  ['output\results_',num2str(alpha*10), '_',num2str(beta*10), '_', num2str(gamma*10) ,'_optimal_solution.mat'];
save(filename, '-struct', 'S');
end
end
%% KPIs calculation
co2_emission = sum(CO2_intensity.*value(P_el_import))*dt; % kg
cost = value(chill_cost_air)+value(chill_cost_ch)+value(hp_cost_DHW_air)+value(hp_cost_DHW_dis)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(cost_PTES) + ...  % CAPEX
              sum(value(P_el_import))*dt*elec_cost;
selfsuff= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;
eff_st=sum(value(hp_out_DHW_dis-hp_in_DHW_dis+Pth_direct_SH+Pth_direct_DHW))/sum(value(chill_out_air-chill_in_air+chill_out_ch-chill_in_ch+hp_out_SH_ch));

%% calculate daily average data
TT_r=[SH_Charge,Cooling_Charge,SH_Discharge_Direct,DHW_Discharge_HP,DHW_Discharge_Direct,DHW_air, SH_air, Cooling_air, Cooling_storage, P_pv', eps_st];

for i=1:floor(length(SH_Charge)/dd)
       TT(i,:)=mean(TT_r(dd*(i-1)+1:dd*i,:),1);
end  

%% plot for operation
figure('Position', [100 100 450 500]);

tiledlayout(3,1);

ax1=nexttile;

    a1 = area([-TT(:,1),-TT(:,2)]);
    a1(1).FaceColor = [0.8500, 0.5, 0.5];
    a1(2).FaceColor = [0.9490, 0.8940, 0.3250];

    hold on 
    a2 = area( [TT(:,3), TT(:,5), TT(:,7),TT(:,6)]);
    a2(1).FaceColor = [0, 1, 0];
    a2(2).FaceColor = [0.8500, 0.3250, 0.0980];
    a2(3).FaceColor = [0.9290, 0.6940, 0.1250];
    a2(4).FaceColor = [0, 0.8470, 0.7410];
    ylabel('Heat (kW)');
    ylim([-700 700]);
    yticks(-600:200:600)

    yyaxis right
    grid on
    plot(TT(:,11),'-','LineWidth',2,'Color','k')
    ylabel('eps');
    ylim([0 1]);
    xlim([1,365]);

legend('SH - charge','Cooling - charge', 'SH - discharge - direct','DHW - discharge - direct','SH - air','DHW - air','eps','NumColumns',4,'Location','southoutside')

ax2=nexttile;
    a3 = area([-TT(:,8),-TT(:,9)]);
    a3(1).FaceColor = [0, 0.4470, 0.7410];
    a3(2).FaceColor = [0, 0, 1]; 
    ylabel('cooling (kW)');
    xlim([1,365]);
    grid on

legend('Cooling - air', 'Cooling - storage','NumColumns',2,'Location','southoutside')

ax3=nexttile;
    a4 = area([TT(:,10)]);
    a4(1).FaceColor = [0, 1, 0];

    ylabel('PV (kW)');
    gca.FontSize=11;

    xlabel('Time (day of the year)')
    legend('PV','NumColumns',3,'Location','southoutside')
    xlim([1,365]);

    linkaxes([ax1 ax2],'x')






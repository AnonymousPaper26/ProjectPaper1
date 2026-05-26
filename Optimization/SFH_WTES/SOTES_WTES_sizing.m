close all;
clear all;

%% load data
import_SOTES_data_dub;

%% input data
Ts_sh        = 35;      % space heating supply temperature (C)
Ts_dhw       = 55;      % domestic hot water supply temperature (C)

c0 = 0.046466474; % the coefficient is the same for both SFH and District
c1 = 0.007710169; % the coefficient is the same for both SFH and District
%% Data import
irradiation=data_all.Irrad;         % solar radiation
SH_Demand=data_all.heat_load;       % space heating
DHW_Demand=data_all.heat_load_dhw;  % domestic hot water
Power_Demand=data_all.elec_load;    % electricity
CO2 = data_all.CO2_intensity;       % CO2 intensity of electricity.
Taa  = data_all.air_temp;           % air temperature.
wind_vel =data_all.wind_vel;        % wind velocity
ghi = data_all.ghi; 

%% resample data
dt=8;   % time resolution in hours
Horizon=floor(8760/dt); % hours

data=[SH_Demand,DHW_Demand,Power_Demand,irradiation./1000,CO2,Taa, wind_vel, ghi]; % in kW, kW/m^2, gCO2/kWh, degC;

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

Power_load=data_r(:,3)';             % kW
pv_irradiation=data_r(:,4)';
CO2_intensity=data_r(:,5)'./1000;    % rescale CO2 intesity to kg/kWh
Ta=data_r(:,6)';                     % degC
V_wind = data_r(:,7)'; 
ghi = data_r(:,8)'; 

%% energy system lifetime
inv_years_WTES=50;                  % lifetime BTES (years)
inv_years_HP=20;                    % lifetime  HP (years)
inv_years_PV=35;                    % lifetime  PV (years)
elec_cost=0.237/1000;               % price of electricity (kEUR/kWh)
CO2_cost=0.5;                       % price of CO2 emissions (EUR/tCO2) 
%% COSTS in kEUR
hp_capital=0.576/inv_years_HP;         % capital cost BTES heat pump (kEUR/kW)
hp_half_capital=0.576/2/inv_years_HP;  % capital cost BTES heat pump (kEUR/kW)
pv_capital=0.2232/inv_years_PV;        % capital cost PV EUR/m^2 --- 223.2 EUR/m2

%% PV generation
S_pv= 45 ;  % m2
eta_ref = 0.21;
beta_ref = 0.35; 
T_ref = 25;
T_noct = 41; 
ghi_noct = 800; % w/m2
P_pv = S_pv*pv_irradiation*eta_ref.*(1-beta_ref/100.*(Ta + (9.5./(5.7+3.8.*V_wind)).*(T_noct-Ta).*ghi./ghi_noct -T_ref));

%% Thermal storage WTES
sizing_options=[0.6, 1.2, 1.8, 2.4, 3, 6, 9, 12, 20, 40, 60, 80,100]; %% sizing scales of WTES 
V= sizing_options;

rho_water = 980;                      % water density kg/m3
cp_water  = 4.186;                    % specific heat kJ/(kg*K)
h_loss    = 0.104/1000;               % heat loss coefficient kW/(m2*K)
H_D = 0.5;                            % height to diameter

D=zeros(1,length(sizing_options));
R=zeros(1,length(sizing_options));
A=zeros(1,length(sizing_options));
H=zeros(1,length(sizing_options));
S_lat=zeros(1,length(sizing_options));

UA_g=zeros(1,length(sizing_options));
UA  =zeros(1,length(sizing_options));
cost_WTES_a=zeros(1,length(sizing_options));

%% calculation of properties in each configuration
for i=1:length(sizing_options)
    D(i) = (4*V(i)/(H_D*pi))^(1/3);
    R(i) = D(i)/2;
    A(i) = pi*R(i)^2;
    H(i) = D(i)*H_D;
    S_lat(i)= pi*D(i)*H(i);
    UA_g(i) = 0*A(i)/1000;         % kW/K, assuming no losses to the ground
    UA(i)   = 1.56*V(i);           % kW/K  for heat exchanger 
end

for i=1:length(sizing_options)
    cost_WTES_a(i)= 3955.3*(V(i)^(0.653))/1000/inv_years_WTES; % k€/y
   
end

%% System constraints 
T_storage_min=35;                   % WTES min temperature (degC)   top layer      
T_storage_max=60;                   % WTES max temperature (degC)   top layer 
Tin = 15;                           % indoor temperature (degC)     
T2 =25;                             % WTES bottom layer temperature

hp_cap_max_SH_air= max(SH_load);   % WTES heat pump capacity limit SH_air/SH_charge (kW)
hp_cap_max_SH_dis = max(SH_load);
hp_cap_max_DHW_dis = max(DHW_load);
hp_cap_max_DHW_air = max(DHW_load);

%% yalmip variables declaration

% node 3 SH_air HP
hp_in_SH_air=sdpvar(1,Horizon);   % electricity input to heat pump
hp_out_SH_air=sdpvar(1,Horizon);  % heat output from heat pump
% node 12 SH_ch HP
hp_in_SH_ch=sdpvar(1,Horizon); 
hp_out_SH_ch=sdpvar(1,Horizon);

% node 7 DHW_dis HP
hp_in_DHW_dis=sdpvar(1,Horizon);
hp_out_DHW_dis=sdpvar(1,Horizon);
% node 10 DHW_air HP
hp_in_DHW_air=sdpvar(1,Horizon);
hp_out_DHW_air=sdpvar(1,Horizon);
% bypass discharge SH
Pth_direct_SH=sdpvar(1,Horizon);
Pth_direct_DHW=sdpvar(1,Horizon);

T_store=sdpvar(1,1); % top layer temp of WTES
eps=sdpvar(1,Horizon+1); % volume fraction of top layer
phi=sdpvar(1,Horizon+1); % assisting variable for linearization

cost_WTES=sdpvar(1,1);
hp_cost_SH_air=sdpvar(1,1);
hp_cost_SH_ch=sdpvar(1,1);
hp_cost_DHW_dis=sdpvar(1,1);
hp_cost_DHW_air=sdpvar(1,1);

P_el_import=sdpvar(1,Horizon);
d=binvar(1,length(sizing_options));
dn=binvar(1,1);

dm=binvar(1,Horizon);  % operating mode
dby_dhw=binvar(1,1);   % bypass option for WTES direct discharge to DHW

DTc = 7;
DTd = 7;
DT1 = 0; % charging
DT2 = 0; % discharging

% capacity variables
hp_cap_SH_air=sdpvar(1,1);
hp_cap_SH_ch=sdpvar(1,1);
hp_cap_DHW_dis=sdpvar(1,1);
hp_cap_DHW_air=sdpvar(1,1);

fx=sdpvar(1,1);
P=sdpvar(1,1);
%% Constraints
th_con=[T_store>=T_storage_min, T_store<=T_storage_max, eps>=0, eps<=1, phi>=0,phi<=T_storage_max,eps(end)==eps(1),phi(end)==phi(1),...
          phi(1:end)==eps(1:end).*T_store,... 
          cost_WTES>=0,cost_WTES<=(max(cost_WTES_a)*1.2), Pth_direct_SH>=0,Pth_direct_SH<=max(SH_load),Pth_direct_DHW>=0,Pth_direct_DHW<=max(DHW_load)];

%% electricity exchange
el_ex_con = [P_el_import>=0,P_el_import<=30];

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

%% WTES storage thermal dynamics
th_speed1=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(1))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(1)*h_loss*(T_store-Tin)-S_lat(1)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(1)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(1)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(1)*DTd, ...
    cost_WTES==cost_WTES_a(1)];
th_speed2=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))- 3600*dt/(rho_water*cp_water*V(2))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(2)*h_loss*(T_store-Tin)-S_lat(2)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(2)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(2)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(2)*DTd, ...
    cost_WTES==cost_WTES_a(2)];
th_speed3=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(3))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(3)*h_loss*(T_store-Tin)-S_lat(3)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(3)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(3)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(3)*DTd, ...
    cost_WTES==cost_WTES_a(3)];
th_speed4=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(4))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(4)*h_loss*(T_store-Tin)-S_lat(4)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(4)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(4)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(4)*DTd, ...
    cost_WTES==cost_WTES_a(4)];
th_speed5=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(5))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(5)*h_loss*(T_store-Tin)-S_lat(5)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(5)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(5)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(5)*DTd, ...
    cost_WTES==cost_WTES_a(5)];
th_speed6=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(6))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(6)*h_loss*(T_store-Tin)-S_lat(6)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(6)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(6)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(6)*DTd, ...
    cost_WTES==cost_WTES_a(6)];
th_speed7=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(7))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(7)*h_loss*(T_store-Tin)-S_lat(7)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(7)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(7)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(7)*DTd, ...
    cost_WTES==cost_WTES_a(7)];
th_speed8=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(8))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(8)*h_loss*(T_store-Tin)-S_lat(8)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(8)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(8)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(8)*DTd, ...
    cost_WTES==cost_WTES_a(8)];
th_speed9=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(9))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(9)*h_loss*(T_store-Tin)-S_lat(9)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(9)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(9)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(9)*DTd, ...
    cost_WTES==cost_WTES_a(9)];
th_speed10=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(10))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(10)*h_loss*(T_store-Tin)-S_lat(10)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(10)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(10)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(10)*DTd, ...
    cost_WTES==cost_WTES_a(10)];
th_speed11=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(11))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(11)*h_loss*(T_store-Tin)-S_lat(11)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(11)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(11)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(11)*DTd, ...
    cost_WTES==cost_WTES_a(11)];
th_speed12=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(12))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(12)*h_loss*(T_store-Tin)-S_lat(12)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(12)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(12)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(12)*DTd, ...
    cost_WTES==cost_WTES_a(12)];
th_speed13=[(phi(2:end)-phi(1:end-1)-T2*eps(2:end)+T2*eps(1:end-1))-3600*dt/(rho_water*cp_water*V(13))*(hp_out_SH_ch(1:end)-Pth_direct_SH(1:end)-Pth_direct_DHW(1:end)...
    -(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))-A(13)*h_loss*(T_store-Tin)-S_lat(13)*h_loss*(phi(1:end-1)-Tin*eps(1:end-1))-S_lat(13)*h_loss*(1-eps(1:end-1))*(T2-Tin))==0,...
    hp_out_SH_ch(1:end)<=dm(1:end)*UA(13)*DTc, ...
    Pth_direct_SH(1:end)+Pth_direct_DHW(1:end)+(hp_out_DHW_dis(1:end)-hp_in_DHW_dis(1:end))<=(1-dm(1:end))*UA(13)*DTd, ...
    cost_WTES==cost_WTES_a(13)];

%%
th_speedn=[T_store==T_storage_min,eps(2:end)==eps(1:end-1),eps(1)==0, phi(2:end)==phi(1:end-1),phi(1)==0,hp_out_SH_ch(1:end)==0,hp_in_SH_ch(1:end)==0, hp_out_DHW_dis(1:end)==0,hp_in_DHW_dis(1:end)==0, Pth_direct_SH(1:end)==0, Pth_direct_DHW(1:end)==0, hp_cap_DHW_dis==0,dby_dhw==0, cost_WTES==0];
 
th_con_store_bool=[sum(d)+dn==1,...
                    implies(d(1),th_speed1),implies(d(2),th_speed2),implies(d(3),th_speed3),implies(d(4),th_speed4),implies(d(5),th_speed5),implies(dn,th_speedn),...
                    implies(d(6),th_speed6),implies(d(7),th_speed7),implies(d(8),th_speed8),implies(d(9),th_speed9),implies(d(10),th_speed10),implies(d(11),th_speed11),implies(d(12),th_speed12),implies(d(13),th_speed13)]; 

% energy  balance electricity
el_con=P_pv(1:Horizon) + P_el_import(1:Horizon) >= Power_load(1:Horizon)+...
       hp_in_SH_air(1:Horizon)+hp_in_SH_ch(1:Horizon)+hp_in_DHW_dis(1:Horizon)+...
       hp_in_DHW_air(1:Horizon);

%% Collect all constraints

% energy balance heating
heat_con_SH = hp_out_SH_air(1:Horizon) + Pth_direct_SH(1:Horizon) == SH_load(1:Horizon);
heat_con_DHW = hp_out_DHW_dis(1:Horizon) + hp_out_DHW_air(1:Horizon) + Pth_direct_DHW(1:Horizon)== DHW_load(1:Horizon);

th_con_by_bool= [implies(T_store>=Ts_dhw, dby_dhw),implies(T_store<=Ts_dhw-0.001, 1-dby_dhw),implies(dby_dhw,[hp_cap_DHW_dis==0,hp_out_DHW_dis(1:end)==0,hp_in_DHW_dis(1:end)==0]), ...
    Pth_direct_DHW(1:end)<=dby_dhw*max(DHW_load)];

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

energybill_ref = 522.58; % CHF/y, fixed PV, no storage
el_ref=3218.69;          % kWh/year, no PV, no storage
el_imported_elec=224.08; % kWh, fixed PV, no storage

social_con=[fx>=-10, fx<=10, P>=-10, P<=10,...
            fx==beta0+beta1*cost_WTES*inv_years_WTES+beta2*(sum(P_el_import)*dt*elec_cost*1000-energybill_ref) + ...
            beta3*((el_ref-sum(P_el_import)*dt+el_imported_elec)/el_ref*100) + ...
            beta4*(d(1)*V(1)+d(2)*V(2)+d(3)*V(3)+d(4)*V(4)+d(5)*V(5)+d(6)*V(6)+d(7)*V(7)+d(8)*V(8)+d(9)*V(9)+d(10)*V(10)+d(11)*V(11)+d(12)*V(12)+d(13)*V(13))+...
            beta5*30+beta6*0+beta7*0+beta8*1+beta9*0+ beta10*0+ ...
            beta11*0+beta12*0, ... 
            P==logistic(fx)];
%%
constraints=[social_con,th_con,el_ex_con, hp_con_SH_air, hp_con_SH_ch, hp_con_SH_air_ch, hp_con_DHW_air,hp_con_DHW_dis,th_con_store_bool,th_con_by_bool,el_con,heat_con_SH,heat_con_DHW];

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
objective= alpha/100/10*4*1000*(hp_cost_DHW_air+hp_cost_DHW_dis+hp_cost_SH_ch+hp_cost_SH_air+ cost_WTES + ...  % CAPEX
           sum(P_el_import)*dt*elec_cost) + ...            % OPEX
           beta/10*sum(CO2_intensity.*P_el_import)*dt -... % CO2
           gamma*(1/10*P*100-10);                          % acceptance

%% Start the optimization
ops=sdpsettings('solver','gurobi','verbose',1,'showprogress',0, 'savesolveroutput',1,'gurobi.TimeLimit',3600, ...
                'gurobi.MIPGap',0.02,'gurobi.NonConvex',2, 'gurobi.MIPFocus',1,'gurobi.FuncNonlinear',0);
diagnostics = optimize(constraints,objective,ops);
solver_out = diagnostics.solveroutput;
x0 = solver_out.result.x;
%% V_WTES
V_WTES= value(d(1)*V(1)+d(2)*V(2)+d(3)*V(3)+d(4)*V(4)+d(5)*V(5)+dn*0+d(6)*V(6)+d(7)*V(7)+d(8)*V(8)+d(9)*V(9)+d(10)*V(10)+d(11)*V(11)+d(12)*V(12)+d(13)*V(13));
disp('V_WTES: '+string(V_WTES) + ' m3');
%% SCOP
COP_SH_air=sum(value(hp_out_SH_air))/sum(value(hp_in_SH_air));
disp('COP_SH_air: '+ string(COP_SH_air));
COP_SH_ch=sum(value(hp_out_SH_ch))/sum(value(hp_in_SH_ch));
disp('COP_SH_ch: '+ string(COP_SH_ch));
COP_DHW_dis=sum(value(hp_out_DHW_dis))/sum(value(hp_in_DHW_dis));
disp('COP_DHW_dis: '+ string(COP_DHW_dis));
COP_DHW_air=sum(value(hp_out_DHW_air))/sum(value(hp_in_DHW_air));
disp('COP_DHW_air: '+ string(COP_DHW_air));

%% extract values
SH_Charge = value(hp_out_SH_ch)';
SH_Discharge_Direct = value(Pth_direct_SH)';
DHW_Discharge_HP = value(hp_out_DHW_dis)';
DHW_air =value(hp_out_DHW_air)';
DHW_Discharge_Direct = value(Pth_direct_DHW)';
SH_air =value(hp_out_SH_air)';
Tst=value(T_store);
eps_st=value(eps(1:end-1))';
phi_st=value(phi(1:end-1))';
%% save all the optimal values
vars = {hp_in_SH_air, hp_out_SH_air, hp_in_SH_ch,hp_out_SH_ch,hp_in_DHW_dis,...
    hp_out_DHW_dis, hp_in_DHW_air,hp_out_DHW_air,Pth_direct_SH,Pth_direct_DHW,T_store,eps,phi...
    cost_WTES,hp_cost_SH_air,hp_cost_SH_ch,hp_cost_DHW_dis,...
    hp_cost_DHW_air,P_el_import,d(1),d(2),d(3),d(4),d(5),dn,d(6),d(7),d(8),d(9),d(10),d(11),d(12),d(13),dm,dby_dhw,hp_cap_SH_air,...
    hp_cap_SH_ch,hp_cap_DHW_dis,hp_cap_DHW_air,fx,P,objective}; % add all your sdpvars here
names = {'hp_in_SH_air', 'hp_out_SH_air', 'hp_in_SH_ch','hp_out_SH_ch','hp_in_DHW_dis',...
    'hp_out_DHW_dis', 'hp_in_DHW_air','hp_out_DHW_air','Pth_direct_SH','Pth_direct_DHW','T_store','eps','phi',...
    'cost_WTES','hp_cost_SH_air','hp_cost_SH_ch','hp_cost_DHW_dis',...
    'hp_cost_DHW_air','P_el_import','d1','d2','d3','d4','d5','dn','d6','d7','d8','d9','d10','d11','d12','d13','dm','dby_dhw','hp_cap_SH_air',...
    'hp_cap_SH_ch','hp_cap_DHW_dis','hp_cap_DHW_air','fx','P','objective'};  % names for saving

S = struct();
for i = 1:numel(vars)
    S.(names{i}) = value(vars{i});
end
%% add KPI calculations
S.('V_WTES')= V_WTES;
S.('runtime')=solver_out.result.runtime;
S.('MipGap')= solver_out.result.mipgap;
S.('co2_emission') = sum(CO2_intensity.*value(P_el_import))*dt; % kg
S.('cost')= value(hp_cost_DHW_air)+value(hp_cost_DHW_dis)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(cost_WTES) + ...  % CAPEX kCHF, PV cost not included
              sum(value(P_el_import))*dt*elec_cost;
S.('selfsuff')= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;
%%
filename =  ['output\results_',num2str(alpha*10), '_',num2str(beta*10), '_', num2str(gamma*10) ,'_optimal_solution.mat'];
save(filename, '-struct', 'S');
end
end
%% KPIs calculation
co2_emission = sum(CO2_intensity.*value(P_el_import))*dt; % kg
cost = value(hp_cost_DHW_air)+value(hp_cost_DHW_dis)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(cost_WTES) + ...  % CAPEX, PV cost not included
              sum(value(P_el_import))*dt*elec_cost;
selfsuff= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;
%% calculate daily average data
dd=3;   % time resolution in day
TT_r=[SH_Charge,SH_Discharge_Direct,SH_air,DHW_Discharge_HP,DHW_Discharge_Direct,DHW_air, P_pv', eps_st];
for i=1:floor(length(SH_Charge)/dd)
       TT(i,:)=mean(TT_r(dd*(i-1)+1:dd*i,:),1);
end  

%% plot opetimal operation
figure('Position', [100 100 450 500]);

tiledlayout(2,1);

ax1=nexttile;

    a1 = area(-[TT(:,1)]);
    a1(1).FaceColor = [0.8500, 0.5, 0.5];

    hold on 
    a2 = area( [TT(:,2),TT(:,3), TT(:,5), TT(:,6)]);
    a2(1).FaceColor = [0, 1, 0];
    a2(2).FaceColor = [0.8500, 0.3250, 0.0980];
    a2(3).FaceColor = [0.9290, 0.6940, 0.1250];
    a2(4).FaceColor = [0, 0.8470, 0.7410];
    ylabel('Heat (kW)');
    ylim([-6 6]);
    yticks(-6:2:6)

    yyaxis right
    grid on
    plot(TT(:,8),'-','LineWidth',2,'Color','k')
    ylabel('eps');
    ylim([0 1]);
    xlim([1,365]);

legend('SH - charge', 'SH - discharge - direct','SH - air','DHW - discharge - direct','DHW - air','eps','NumColumns',4,'Location','southoutside')

ax2=nexttile;
    a3 = area([TT(:,7)]);
    a3(1).FaceColor = [0, 1, 0];

    ylabel('PV (kW)');
    gca.FontSize=11;

    xlabel('Time (day of the year)')
    legend('PV','NumColumns',3,'Location','southoutside')
    xlim([1,365]);

    linkaxes([ax1 ax2],'x')


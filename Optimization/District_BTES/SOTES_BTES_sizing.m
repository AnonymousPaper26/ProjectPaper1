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
irradiation=data_all.Irrad;      %solar radiation
SH_Demand=data_all.heat_load;    % space heating
DHW_Demand=data_all.heat_load_dhw;  % domestic hot water
Cool_Demand=data_all.cool_load;   %cooling
Power_Demand=data_all.elec_load;  %electricity
CO2 = data_all.CO2_intensity;     % CO2 intensity of electricity.
Taa  = data_all.air_temp;         % air temperature.
wind_vel =data_all.wind_vel;      % wind velocity
ghi = data_all.ghi; 

%% resample data
dt=8;   % time resolution in hours
dd=3;
% Optimization horizon
Horizon=floor(8760/dt); % hours

data=[SH_Demand,DHW_Demand,Cool_Demand,Power_Demand,1/1000*irradiation,CO2,Taa, wind_vel, ghi]; % in kW, kW/m^2, gCO2/kWh, degC;

% average to new time resolution (dt)
for i=1:floor(length(Power_Demand)/dt)
        data_r(i,:)=mean(data(dt*(i-1)+1:dt*i,:),1);
end   

%% arrays for the optimization
SH_load=data_r(:,1)';                 % kW
DHW_load=data_r(:,2)';                % kW
Cool_load=data_r(:,3)';               % kW

SH_load( SH_load < 0 ) = 0;
DHW_load( DHW_load < 0 ) = 0;
Cool_load( Cool_load < 0 ) = 0;

Power_load=data_r(:,4)';                % kW
pv_irradiation=data_r(:,5)';
CO2_intensity=data_r(:,6)'./1000;       % rescale CO2 intesity to kg/kWh
Ta=data_r(:,7)';                        % degC
V_wind = data_r(:,8)'; 
ghi = data_r(:,9)'; 

%% energy system lifetime
inv_years_BTES=50;                   % lifetime BTES (years)
inv_years_HP=20;                     % lifetime  HP (years)
inv_years_PV=35;                     % lifetime  PV (years)
elec_cost=0.237/1000;                % price of electricity (kEUR/kWh)
CO2_cost=0.5;                        % price of CO2 emissions (EUR/tCO2) 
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

%% Thermal storage
Vmax = 600000;                      % upper bounds of BTES, m3
sizing_options = [0.2,0.3,0.4,0.5,0.6,0.8,1.0];  %% sizing scales of BTES
V= sizing_options*Vmax;
k_gr=2.4;                           % ground conductivity W/mK
h=21.2;                             % dimensionless coefficient ground losses steady-state
Ui=0.14/1000;                       % U value of top insulation  kW/(m2K)
lambda_g =2.4/1000;                 % ground thermal conductivity  kW/(mK)
c_gr=2200;                          % ground heat capacity KJ/m3K
H_D = 1.0;                          % height to diameter
di  = 0.2;                          % insulation thickness, m
Tg=11;

D=zeros(1,length(sizing_options));
R=zeros(1,length(sizing_options));
A=zeros(1,length(sizing_options));
H=zeros(1,length(sizing_options));
UA_a=zeros(1,length(sizing_options));
UA_g=zeros(1,length(sizing_options));
UA  =zeros(1,length(sizing_options));
th_cap = zeros(1,length(sizing_options));
cost_BTES_a=zeros(1,length(sizing_options));

%% calculation of properties in each configuration
for i=1:length(sizing_options)
    D(i) = (4*V(i)/(H_D*pi))^(1/3);
    R(i) = D(i)/2;
    A(i) = pi*R(i)^2;
    H(i) = V(i)/A(i);
    UA_a(i) = Ui*(A(i)+2*pi*R(i)*di);   % kW/K 
    UA_g(i) = lambda_g*R(i)*h;          % kW/K
    UA(i)   = 0.188*V(i)/1000;          % kW/K  
end

for i=1:length(sizing_options)
    th_cap(i)=V(i)*c_gr/3600;
    cost_BTES_a(i)=V(i)*4.84/1000/inv_years_BTES;   % 4.84 €/m3 ---> k€/y
end

%% System constraints 
T_storage_min=11;                    % BTES min temperature (degC)        
T_storage_max=55;                    % BTES max temperature (degC)
T_init_min=11;                       % BTES min initial temperature (degC)
T_init_max=55;                       % BTES max initial temperature (degC)

hp_cap_max_SH_air=1.3*(max(SH_load)+max(DHW_load));   % BTES heat pump capacity limit SH_air/SH_charge (kW)
hp_cap_max_SH_dis = max(SH_load);
hp_cap_max_DHW_dis = max(DHW_load);
hp_cap_max_DHW_air = max(DHW_load);
chill_cap_max=max(Cool_load);       % BTES chiller capacity limit (kW)

%% yalmip variables declaration

% node 3 SH_air HP
hp_in_SH_air=sdpvar(1,Horizon);  % electricity input to heat pump
hp_out_SH_air=sdpvar(1,Horizon);  % heat output from heat pump
% node 13 SH_ch HP
hp_in_SH_ch=sdpvar(1,Horizon); 
hp_out_SH_ch=sdpvar(1,Horizon);
% node 18 SH_dis HP
hp_in_SH_dis=sdpvar(1,Horizon);
hp_out_SH_dis=sdpvar(1,Horizon);
% node 7 DHW_dis HP
hp_in_DHW_dis=sdpvar(1,Horizon);
hp_out_DHW_dis=sdpvar(1,Horizon);
% node 10 DHW_air HP
hp_in_DHW_air=sdpvar(1,Horizon);
hp_out_DHW_air=sdpvar(1,Horizon);
% bypass discharge SH
Pth_direct=sdpvar(1,Horizon);

T_store=sdpvar(1,Horizon+1);
% node 12 cooling_air chiller
chill_in_air=sdpvar(1,Horizon);
chill_out_air=sdpvar(1,Horizon);
% node 11 cooling_storage chiller
chill_in_ch=sdpvar(1,Horizon);
chill_out_ch=sdpvar(1,Horizon);

cost_BTES=sdpvar(1,1);
hp_cost_SH_air=sdpvar(1,1);
hp_cost_SH_ch=sdpvar(1,1);
hp_cost_SH_dis=sdpvar(1,1);
hp_cost_DHW_dis=sdpvar(1,1);
hp_cost_DHW_air=sdpvar(1,1);
chill_cost_air=sdpvar(1,1);
chill_cost_ch=sdpvar(1,1);

P_el_import=sdpvar(1,Horizon);

d1=binvar(1,1);
d2=binvar(1,1);
d3=binvar(1,1);
d4=binvar(1,1);
d5=binvar(1,1);
dn=binvar(1,1);

d6=binvar(1,1);
d7=binvar(1,1);
dby=binvar(1,Horizon); % bypass option for BTES direct discharge

DTc = 15;
DTd = 10;
DT1 = 15; % charging
DT2 = 0;  % discharging

% capacity variables
hp_cap_SH_air=sdpvar(1,1);
hp_cap_SH_ch=sdpvar(1,1);
hp_cap_SH_dis=sdpvar(1,1);
hp_cap_DHW_dis=sdpvar(1,1);
hp_cap_DHW_air=sdpvar(1,1);
chill_cap_air=sdpvar(1,1);
chill_cap_ch=sdpvar(1,1);

fx=sdpvar(1,1);
P=sdpvar(1,1);
%% Constraints
th_con=[T_store>=T_storage_min, T_store<=T_storage_max,T_store(end)==T_store(1), cost_BTES>=0,cost_BTES<=(max(cost_BTES_a)*1.2), Pth_direct>=0,Pth_direct<=max(SH_load)];

%% electricity exchange
el_ex_con = [P_el_import>=0,P_el_import<=500];
%% cooling chillers
chill_air_con=[chill_cap_air>=0, chill_cap_air<=chill_cap_max,  chill_out_air>=0, chill_out_air<=2*chill_cap_max, chill_out_air<=2*chill_cap_air, (chill_out_air-chill_in_air)<=chill_cap_air, chill_in_air>=0, chill_in_air<=chill_cap_air, chill_in_air<=chill_cap_max, chill_cost_air>=0, chill_cost_air<=chill_cap_max*chill_capital, chill_cost_air==chill_cap_air*chill_capital, chill_in_air==chill_out_air.*(c0+c1*(Ta-(Ts_cool-DT2)))];
chill_ch_con=[chill_cap_ch>=0, chill_cap_ch<=chill_cap_max, chill_out_ch>=0, chill_out_ch<=2*chill_cap_max, chill_out_ch<=2*chill_cap_ch, (chill_out_ch-chill_in_ch)<=chill_cap_ch, chill_in_ch>=0, chill_in_ch<=chill_cap_ch, chill_in_ch<=chill_cap_max, chill_cost_ch>=0, chill_cost_ch<=chill_cap_max*chill_capital, chill_cost_ch==chill_cap_ch*chill_capital, chill_in_ch==chill_out_ch.*(c0+ c1*((T_store(1:end-1)+DT1)-Ts_cool))];

%% space heating heat pumps
hp_con_SH_air=[hp_cap_SH_air>=0, hp_cap_SH_air<=hp_cap_max_SH_air, hp_out_SH_air>=0, hp_out_SH_air<=hp_cap_SH_air, hp_out_SH_air<=hp_cap_max_SH_air, hp_in_SH_air>=0,hp_in_SH_air<=hp_cap_SH_air, hp_in_SH_air<=hp_cap_max_SH_air,...
     hp_cost_SH_air>=0, hp_cost_SH_air<=hp_cap_max_SH_air*hp_half_capital, hp_cost_SH_air==hp_cap_SH_air*hp_half_capital, hp_in_SH_air==hp_out_SH_air.*(c0+ c1*(Ts_sh-(Ta-DT2)))];

hp_con_SH_ch=[hp_cap_SH_ch>=0, hp_cap_SH_ch<=hp_cap_max_SH_air, hp_out_SH_ch>=0, hp_out_SH_ch<=hp_cap_SH_ch, hp_out_SH_ch<=hp_cap_max_SH_air, hp_in_SH_ch>=0, hp_in_SH_ch<=hp_cap_SH_ch, hp_in_SH_ch<=hp_cap_max_SH_air,...
      hp_cost_SH_ch>=0, hp_cost_SH_ch<=hp_cap_max_SH_air*hp_half_capital, hp_cost_SH_ch==hp_cap_SH_ch*hp_half_capital,...
    hp_in_SH_ch==hp_out_SH_ch.*(c0+ c1*(T_store(1:end-1)+DT1-Ta(1:end)));];
           
hp_con_SH_air_ch =[hp_cap_SH_air==hp_cap_SH_ch, hp_out_SH_air + hp_out_SH_ch>=0,hp_out_SH_air + hp_out_SH_ch <= hp_cap_SH_air, hp_out_SH_air + hp_out_SH_ch<=hp_cap_max_SH_air]; % constraints of combine SH_air and SH_ch as one HP

hp_con_SH_dis=[hp_cap_SH_dis>=0, hp_cap_SH_dis<=hp_cap_max_SH_dis, hp_out_SH_dis>=0, hp_out_SH_dis<=hp_cap_SH_dis,hp_out_SH_dis<=hp_cap_max_SH_dis, hp_in_SH_dis>=0,hp_in_SH_dis<=hp_cap_SH_dis, hp_in_SH_dis<=hp_cap_max_SH_dis, ...
     hp_cost_SH_dis>=0, hp_cost_SH_dis<=hp_cap_max_SH_dis*hp_capital, hp_cost_SH_dis==hp_cap_SH_dis*hp_capital, hp_in_SH_dis==hp_out_SH_dis.*(c0+ c1*(Ts_sh-(T_store(1:end-1)-DT2)))];

%% DHW heat pumps
hp_con_DHW_dis=[hp_cap_DHW_dis>=0, hp_cap_DHW_dis<=hp_cap_max_DHW_dis, hp_out_DHW_dis>=0, hp_out_DHW_dis<=hp_cap_DHW_dis, hp_out_DHW_dis<=hp_cap_max_DHW_dis, hp_in_DHW_dis>=0,hp_in_DHW_dis<=hp_cap_DHW_dis, hp_in_DHW_dis<=hp_cap_max_DHW_dis, ...
     hp_cost_DHW_dis>=0, hp_cost_DHW_dis<=hp_cap_max_DHW_dis*hp_capital, hp_cost_DHW_dis==hp_cap_DHW_dis*hp_capital, hp_in_DHW_dis==hp_out_DHW_dis.*(c0+ c1*(Ts_dhw-(T_store(1:end-1)-DT2)))];
hp_con_DHW_air=[hp_cap_DHW_air>=0, hp_cap_DHW_air<=hp_cap_max_DHW_air, hp_out_DHW_air>=0, hp_out_DHW_air<=hp_cap_DHW_air, hp_out_DHW_air<=hp_cap_max_DHW_air, hp_in_DHW_air>=0,hp_in_DHW_air<=hp_cap_DHW_air, hp_in_DHW_air<=hp_cap_max_DHW_air,...
     hp_cost_DHW_air>=0, hp_cost_DHW_air<=hp_cap_max_DHW_air*hp_capital, hp_cost_DHW_air==hp_cap_DHW_air*hp_capital, hp_in_DHW_air==hp_out_DHW_air.*(c0+ c1*(Ts_dhw-(Ta-DT2)))];

%% modified no 2nd law
th_speed1=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct(1:end)-(hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end)) ...  
    -UA_a(1)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(1)*(T_store(1:end-1)-Tg))*(dt/th_cap(1))==0, ...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(1)*DTc, ...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end))<=UA(1)*DTd, ...
    cost_BTES==cost_BTES_a(1)];
th_speed2=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct(1:end)-(hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end)) ...  
    -UA_a(2)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(2)*(T_store(1:end-1)-Tg))*(dt/th_cap(2))==0, ...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(2)*DTc, ...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end))<=UA(2)*DTd, ...
    cost_BTES==cost_BTES_a(2)];
th_speed3=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct(1:end)-(hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end)) ...  
    -UA_a(3)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(3)*(T_store(1:end-1)-Tg))*(dt/th_cap(3))==0, ...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(3)*DTc, ...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end))<=UA(3)*DTd, ...
    cost_BTES==cost_BTES_a(3)];
th_speed4=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)-Pth_direct(1:end)-(hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end)) ...  
    -UA_a(4)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(4)*(T_store(1:end-1)-Tg))*(dt/th_cap(4))==0, ...
    hp_out_SH_ch(1:end)+chill_out_ch(1:end)<=UA(4)*DTc, ...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end))<=UA(4)*DTd, ...
    cost_BTES==cost_BTES_a(4)];
th_speed5=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)- Pth_direct(1:end) - (hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end))...  
    -UA_a(5)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(5)*(T_store(1:end-1)-Tg))*(dt/th_cap(5))==0, ...
    hp_out_SH_ch(1:end) + chill_out_ch(1:end)<= UA(5)*DTc,...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end)) <= UA(5)*DTd,...
    cost_BTES==cost_BTES_a(5)];
th_speed6=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)- Pth_direct(1:end) - (hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end))...  
    -UA_a(6)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(6)*(T_store(1:end-1)-Tg))*(dt/th_cap(6))==0, ...
    hp_out_SH_ch(1:end) + chill_out_ch(1:end)<= UA(6)*DTc,...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end)) <= UA(6)*DTd,...
    cost_BTES==cost_BTES_a(6)];
th_speed7=[T_store(2:end)-T_store(1:end-1)-(hp_out_SH_ch(1:end)+chill_out_ch(1:end)- Pth_direct(1:end) - (hp_out_SH_dis(1:end))-(hp_out_DHW_dis(1:end))...  
    -UA_a(7)*(T_store(1:end-1)-Ta(1:end)) ...
    -UA_g(7)*(T_store(1:end-1)-Tg))*(dt/th_cap(7))==0, ...
    hp_out_SH_ch(1:end) + chill_out_ch(1:end)<= UA(7)*DTc,...
    Pth_direct(1:end)+(hp_out_SH_dis(1:end))+(hp_out_DHW_dis(1:end)) <= UA(7)*DTd,...
    cost_BTES==cost_BTES_a(7)];
%%
th_speedn=[T_store(2:end)==T_store(1:end-1),T_store(1)==Tg+1, hp_out_SH_ch(1:end)==0, chill_out_ch(1:end)==0, hp_out_SH_dis(1:end)==0, hp_out_DHW_dis(1:end)==0, Pth_direct(1:end)==0, hp_cap_SH_dis==0, hp_cap_DHW_dis==0, chill_cap_ch==0, cost_BTES==0]; 
th_con_store_bool=[d1+d2+d3+d4+d5+dn+d6+d7==1,implies(d1,th_speed1),implies(d2,th_speed2),implies(d3,th_speed3),implies(d4,th_speed4),implies(d5,th_speed5),implies(dn,th_speedn),...
                    implies(d6,th_speed6),implies(d7,th_speed7)]; 
% energy  balance cooling
cool_con=chill_out_air(1:Horizon)- chill_in_air(1:Horizon) + chill_out_ch(1:Horizon)- chill_in_ch(1:Horizon) == Cool_load(1:Horizon);

% energy  balance electricity
el_con=P_pv(1:Horizon) + P_el_import(1:Horizon) >= Power_load(1:Horizon)+...
       hp_in_SH_air(1:Horizon)+hp_in_SH_ch(1:Horizon)+hp_in_SH_dis(1:Horizon)+hp_in_DHW_dis(1:Horizon)+...
       hp_in_DHW_air(1:Horizon)+chill_in_ch(1:Horizon)+chill_in_air(1:Horizon);

%% Collect all constraints

% energy balance heating
heat_con_SH = hp_out_SH_air(1:Horizon) + hp_out_SH_dis(1:Horizon)+ Pth_direct(1:Horizon) == SH_load(1:Horizon);
heat_con_DHW = hp_out_DHW_dis(1:Horizon) + hp_out_DHW_air(1:Horizon) == DHW_load(1:Horizon);
constraints_var = [];

for kk=1:Horizon
    constraints_var = [constraints_var, ...
    implies(T_store(kk)>=Ts_sh, dby(kk))
    implies(T_store(kk)<=Ts_sh, 1-dby(kk))
    implies(dby(kk),[hp_out_SH_dis(kk)==0, hp_in_SH_dis(kk)==0]),...
    implies(1-dby(kk),Pth_direct(kk)==0)];
 
end   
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
            fx==beta0+beta1*70+beta2*cost_BTES*50/1000+beta3*(sum(P_el_import)*dt*elec_cost-energybill_ref)*1000/284 + ...
            beta4*((el_ref-sum(P_el_import)*dt+el_imported_elec)/el_ref*100) + beta5*(d1*V(1)+d2*V(2)+d3*V(3)+d4*V(4)+d5*V(5)+d6*V(6)+d7*V(7))/1000+beta6*30+beta7*0+beta8*0+beta9*0+beta10*0+ ...
            beta11*0+beta12*0+beta13*1+beta14*0+beta15*0+beta16*1, ... 
            P==logistic(fx)]; 
%%
constraints=[social_con,th_con,el_ex_con,chill_air_con, chill_ch_con, hp_con_SH_air, hp_con_SH_ch, hp_con_SH_air_ch,hp_con_SH_dis, hp_con_DHW_air,hp_con_DHW_dis,th_con_store_bool,cool_con,el_con,heat_con_SH,heat_con_DHW,constraints_var];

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
objective= alpha/4*(chill_cost_air+chill_cost_ch+hp_cost_DHW_air+hp_cost_DHW_dis+hp_cost_SH_ch+hp_cost_SH_air+hp_cost_SH_dis+ cost_BTES + ...  % CAPEX
           sum(P_el_import)*dt*elec_cost) + ...            % OPEX
           beta/1000*sum(CO2_intensity.*P_el_import)*dt - ... %CO2
           gamma*(1/4*P*100-20);                            % acceptance

%% Start the optimization
ops=sdpsettings('solver','gurobi','verbose',1,'showprogress',0, 'savesolveroutput',1,'gurobi.TimeLimit',7200, ...
                'gurobi.MIPGap',0.02,'gurobi.MIPFocus',1, 'gurobi.FuncNonlinear',0);

diagnostics = optimize(constraints,objective,ops);
solver_out = diagnostics.solveroutput;
x0 = solver_out.result.x;
%% V_BTES
V_BTES = value(d1*V(1)+d2*V(2)+d3*V(3)+d4*V(4)+d5*V(5)+dn*0+d6*V(6)+d7*V(7));
disp('V_BTES: '+string(V_BTES) + ' m3');
%% SCOP
COP_SH_air=sum(value(hp_out_SH_air))/sum(value(hp_in_SH_air));
disp('COP_SH_air: '+ string(COP_SH_air));
COP_SH_ch=sum(value(hp_out_SH_ch))/sum(value(hp_in_SH_ch));
disp('COP_SH_ch: '+ string(COP_SH_ch));
COP_SH_dis=sum(value(hp_out_SH_dis))/sum(value(hp_in_SH_dis));
disp('COP_SH_dis: '+ string(COP_SH_dis));
COP_DHW_dis=sum(value(hp_out_DHW_dis))/sum(value(hp_in_DHW_dis));
disp('COP_DHW_dis: '+ string(COP_DHW_dis));
COP_chill_ch=sum(value(chill_out_ch)-value(chill_in_ch))/sum(value(chill_in_ch));
disp('COP_Chiller_ch: '+ string(COP_chill_ch));
COP_chill_air=sum(value(chill_out_air)-value(chill_in_air))/sum(value(chill_in_air));
disp('COP_Chiller_air: '+ string(COP_chill_air));

%% extract values
SH_Charge = value(hp_out_SH_ch)';
Cooling_Charge = value(chill_out_ch)';
SH_Discharge_HP= value(hp_out_SH_dis)';
SH_Discharge_Direct = value(Pth_direct)';
DHW_Discharge_HP = value(hp_out_DHW_dis)';
DHW_air =value(hp_out_DHW_air)';
SH_air =value(hp_out_SH_air)';
Cooling_air =value(chill_out_air-chill_in_air)';
Cooling_storage=value(chill_out_ch-chill_in_ch)';
Tst=value(T_store(1:end-1))';

%% save all the optimal values
vars = {hp_in_SH_air, hp_out_SH_air, hp_in_SH_ch,hp_out_SH_ch,hp_in_SH_dis,hp_out_SH_dis,hp_in_DHW_dis,...
    hp_out_DHW_dis, hp_in_DHW_air,hp_out_DHW_air,Pth_direct,T_store,chill_in_air,chill_out_air,...
    chill_in_ch,chill_out_ch,cost_BTES,hp_cost_SH_air,hp_cost_SH_ch,hp_cost_SH_dis,hp_cost_DHW_dis,...
    hp_cost_DHW_air,chill_cost_air,chill_cost_ch,P_el_import,d1,d2,d3,d4,d5,dn,d6,d7,dby, hp_cap_SH_air,...
    hp_cap_SH_ch,hp_cap_SH_dis,hp_cap_DHW_dis,hp_cap_DHW_air,chill_cap_air,chill_cap_ch,fx,P,objective}; % add all your sdpvars here
names = {'hp_in_SH_air', 'hp_out_SH_air', 'hp_in_SH_ch','hp_out_SH_ch','hp_in_SH_dis','hp_out_SH_dis','hp_in_DHW_dis',...
    'hp_out_DHW_dis', 'hp_in_DHW_air','hp_out_DHW_air','Pth_direct','T_store','chill_in_air','chill_out_air',...
    'chill_in_ch','chill_out_ch','cost_BTES','hp_cost_SH_air','hp_cost_SH_ch','hp_cost_SH_dis','hp_cost_DHW_dis',...
    'hp_cost_DHW_air','chill_cost_air','chill_cost_ch','P_el_import','d1','d2','d3','d4','d5','dn','d6','d7','dby','hp_cap_SH_air',...
    'hp_cap_SH_ch','hp_cap_SH_dis','hp_cap_DHW_dis','hp_cap_DHW_air','chill_cap_air','chill_cap_ch','fx','P','objective'};  % names for saving

S = struct();
for i = 1:numel(vars)
    S.(names{i}) = value(vars{i});
end
%% add KPI calculations
S.('V_BTES')= V_BTES;
S.('runtime')=solver_out.result.runtime;
S.('MipGap')= solver_out.result.mipgap;
S.('co2_emission') = sum(CO2_intensity.*value(P_el_import))*dt; % kg
S.('cost')= value(chill_cost_air)+value(chill_cost_ch)+value(hp_cost_DHW_air)+value(hp_cost_DHW_dis)+...
              value(hp_cost_SH_ch)+value(hp_cost_SH_air)+value(hp_cost_SH_dis)+value(cost_BTES) + ...  % CAPEX，PV cost not included
              sum(value(P_el_import))*dt*elec_cost;
S.('selfsuff')= (el_ref-sum(value(P_el_import))*dt+el_imported_elec)/el_ref*100;
%%
filename =  ['output\results_',num2str(alpha*10), '_',num2str(beta*10), '_', num2str(gamma*10) ,'_optimal_solution.mat'];
save(filename, '-struct', 'S');
end
end

%% calculat daily average

TT_r=[SH_Charge,Cooling_Charge,SH_Discharge_HP,SH_Discharge_Direct,DHW_Discharge_HP,DHW_air, SH_air, Cooling_air, Cooling_storage, P_pv', Tst];

for i=1:floor(length(SH_Charge)/dd)
       TT(i,:)=mean(TT_r(dd*(i-1)+1:dd*i,:),1);
end  

%% plot
figure('Position', [100 100 450 500]);

tiledlayout(3,1);

ax1=nexttile;

    a1 = area([-TT(:,1),-TT(:,2)]);
    a1(1).FaceColor = [0.8500, 0.5, 0.5];
    a1(2).FaceColor = [0.9490, 0.8940, 0.3250];

    hold on 
    a2 = area( [TT(:,4),TT(:,3), TT(:,5), TT(:,7),TT(:,6)]);
    a2(1).FaceColor = [0, 1, 0];
    a2(2).FaceColor = [0.8500, 0.3250, 0.0980];
    a2(3).FaceColor = [0.9290, 0.6940, 0.1250];
    a2(4).FaceColor = [0, 0.8470, 0.7410];
    a2(5).FaceColor = [0, 0.9470, 0.9410];	
    ylabel('Heat (kW)');
    ylim([-1000 600]);
    yticks(-1000:200:500)
    yyaxis right
    grid on
    plot(TT(:,11),'-','LineWidth',2,'Color','r')
    ylabel('Temperature');
    ylim([5 50]);
    xlim([1,365]);

legend('SH - charge','Cooling - charge', 'SH - discharge - direct','SH - discharge - HP','DHW - discharge - HP','SH - air','DHW - air','T','NumColumns',4,'Location','southoutside')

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






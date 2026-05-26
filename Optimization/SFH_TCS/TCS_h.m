function h = TCS_h(Xw)
% Calculate specific enthalpy
% Unit: kJ/kg

h = (-4.4826*Xw^3 + 1130.9*Xw^2 - 98569*Xw + 3e6)/1000; %kJ/kg
end 
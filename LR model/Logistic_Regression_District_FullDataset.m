% Description 
% district dataset + 8 cleaning steps + 2 treatment methods applied to 'Choice' based on rating --> renamed as 'Like'

clearvars
close all

% R_META = readtable('Reb_conjoint_new.csv');
DATA_Dist = readtable('conjoint_selected_attributes_District.csv');
VariableHeadings = readtable('Variables_META_DATA.xlsx');

%% Selecting variables for district Analysis

DATA_Dist = DATA_Dist(:,{'sample','respondent_id','task','concept','sex','age','language',...
    'interviewLength','att1_storagematerial_district', 'att2_ownership_district','att3_investmentcost_district','att4_energybill_district',...
    'att5_selfsufficiency_district','att6_size_district','att7_envimpact_district','att8_doubleuse_district','att9_politicalprocess_district','choice_based','rating_based'});

%% Converting categorical to numerical where possible

% Ownership (public percentage)
DATA_Dist.att2_ownership_district(DATA_Dist.att2_ownership_district==1) = 0; 
DATA_Dist.att2_ownership_district(DATA_Dist.att2_ownership_district==2) = 30;
DATA_Dist.att2_ownership_district(DATA_Dist.att2_ownership_district==3) = 70;
DATA_Dist.att2_ownership_district(DATA_Dist.att2_ownership_district==4) = 100;
%%
% Investment Cost
DATA_Dist.att3_investmentcost_district(DATA_Dist.att3_investmentcost_district==1) = 0.5; % unit in mCHF
DATA_Dist.att3_investmentcost_district(DATA_Dist.att3_investmentcost_district==2) = 1;
DATA_Dist.att3_investmentcost_district(DATA_Dist.att3_investmentcost_district==3) = 3;
DATA_Dist.att3_investmentcost_district(DATA_Dist.att3_investmentcost_district==4) = 10;
DATA_Dist.att3_investmentcost_district(DATA_Dist.att3_investmentcost_district==5) = 30;
%%

% Energy Bill
DATA_Dist.att4_energybill_district(DATA_Dist.att4_energybill_district==1) = 200;
DATA_Dist.att4_energybill_district(DATA_Dist.att4_energybill_district==2) = 50;
DATA_Dist.att4_energybill_district(DATA_Dist.att4_energybill_district==3) = 0;%CHF/y
DATA_Dist.att4_energybill_district(DATA_Dist.att4_energybill_district==4) = -50;
DATA_Dist.att4_energybill_district(DATA_Dist.att4_energybill_district==5) = -200;

% Self Sufficiency
DATA_Dist.att5_selfsufficiency_district(DATA_Dist.att5_selfsufficiency_district==1) = 40;
DATA_Dist.att5_selfsufficiency_district(DATA_Dist.att5_selfsufficiency_district==2) = 60;
DATA_Dist.att5_selfsufficiency_district(DATA_Dist.att5_selfsufficiency_district==3) = 80;
DATA_Dist.att5_selfsufficiency_district(DATA_Dist.att5_selfsufficiency_district==4) = 100;

% Adding under/above variable as a new attribute
DATA_Dist.att10_position_district(ismember(DATA_Dist.att6_size_district,[1,2,3,4,5,6])) = 1; % Above
DATA_Dist.att10_position_district(ismember(DATA_Dist.att6_size_district,[7,8,9,10,11,12])) = 2; % Below

size_scale = 1000;
% Size
DATA_Dist.att6_size_D=DATA_Dist.att6_size_district;
DATA_Dist.att6_size_D(ismember(DATA_Dist.att6_size_district,[1,7])) = 1000/size_scale; % km3
DATA_Dist.att6_size_D(DATA_Dist.att6_size_district==2) = 2500/size_scale;
DATA_Dist.att6_size_D(ismember(DATA_Dist.att6_size_district,[3,10])) = 5000/size_scale; 
DATA_Dist.att6_size_D(ismember(DATA_Dist.att6_size_district,[5,8])) = 10000/size_scale; 
DATA_Dist.att6_size_D(DATA_Dist.att6_size_district==4) = 12500/size_scale;
DATA_Dist.att6_size_D(ismember(DATA_Dist.att6_size_district,[6,9])) = 25000/size_scale; 
DATA_Dist.att6_size_D(DATA_Dist.att6_size_district==11) = 50000/size_scale;
DATA_Dist.att6_size_D(DATA_Dist.att6_size_district==12) = 125000/size_scale;

%%
DATA_Dist.att6_size_district = [];
DATA_Dist = renamevars(DATA_Dist, "att6_size_D", "att6_size_district");
%%
% Env. Impact
DATA_Dist.att7_envimpact_district(DATA_Dist.att7_envimpact_district==1) = 5;
DATA_Dist.att7_envimpact_district(DATA_Dist.att7_envimpact_district==2) = 10;
DATA_Dist.att7_envimpact_district(DATA_Dist.att7_envimpact_district==3) = 20;
DATA_Dist.att7_envimpact_district(DATA_Dist.att7_envimpact_district==4) = 50;

%% Converting numerical categories to strings

% Storage Material
DATA_Dist.att1_storagematerial_district = string(DATA_Dist.att1_storagematerial_district);
    DATA_Dist.att1_storagematerial_district(DATA_Dist.att1_storagematerial_district=="1") = "water";
    DATA_Dist.att1_storagematerial_district(DATA_Dist.att1_storagematerial_district=="2") = "ice";
    DATA_Dist.att1_storagematerial_district(DATA_Dist.att1_storagematerial_district=="3") = "salt";
    DATA_Dist.att1_storagematerial_district(DATA_Dist.att1_storagematerial_district=="4") = "wax";
    DATA_Dist.att1_storagematerial_district(DATA_Dist.att1_storagematerial_district=="5") = "chemical";
    DATA_Dist.att1_storagematerial_district(DATA_Dist.att1_storagematerial_district=="6") = "borehole";    

 % Position
DATA_Dist.att10_position_district = string(DATA_Dist.att10_position_district);
    DATA_Dist.att10_position_district(DATA_Dist.att10_position_district=="1") = "A";
    DATA_Dist.att10_position_district(DATA_Dist.att10_position_district=="2") = "B";

 % Double Use
DATA_Dist.att8_doubleuse_district = string(DATA_Dist.att8_doubleuse_district);
    DATA_Dist.att8_doubleuse_district(DATA_Dist.att8_doubleuse_district=="1") = "S";
    DATA_Dist.att8_doubleuse_district(DATA_Dist.att8_doubleuse_district=="2") = "D";  

 % Political process
DATA_Dist.att9_politicalprocess_district = string(DATA_Dist.att9_politicalprocess_district);
    DATA_Dist.att9_politicalprocess_district(DATA_Dist.att9_politicalprocess_district=="1") = "MA";  % the municipal administration
    DATA_Dist.att9_politicalprocess_district(DATA_Dist.att9_politicalprocess_district=="2") = "MP";   % the municipal parliament  
    DATA_Dist.att9_politicalprocess_district(DATA_Dist.att9_politicalprocess_district=="3") = "CM";   % the community meeting   
    DATA_Dist.att9_politicalprocess_district(DATA_Dist.att9_politicalprocess_district=="4") = "CV";   % the community vote  

 % Regroup age by categories: 1: <30 ,2: 30-50, 3: 50-70, 4: >70

DATA_Dist.CAge(DATA_Dist.age<30)="young";
DATA_Dist.CAge(DATA_Dist.age>=30 & DATA_Dist.age<50)="middle";
DATA_Dist.CAge(DATA_Dist.age>=50 & DATA_Dist.age<70)="senior";
DATA_Dist.CAge(DATA_Dist.age>=70)="old";

%% Selecting variables for master table
  
Data_MT = DATA_Dist(:,{'sample','respondent_id','task','concept','sex','age','CAge','language',...
    'interviewLength','att1_storagematerial_district','att2_ownership_district','att3_investmentcost_district','att4_energybill_district',...
    'att5_selfsufficiency_district','att6_size_district','att7_envimpact_district','att8_doubleuse_district','att9_politicalprocess_district','att10_position_district',...
    'choice_based','rating_based'}); 

%% Application of cleaning steps

% Cleaning step: 1, gender: exclude non binary category
Data_MT.pickSex(Data_MT.sex~="Keine Angabe")=1;

% Cleanig step: 2, Exclude 'interview length < 5 minutes = <300 sec'
resID = unique(Data_MT.respondent_id)';

    for id = resID
    pickTime =[];    
    pickTime = mean(Data_MT.interviewLength(Data_MT.respondent_id==id)>=300);
    Data_MT.pickInLength(Data_MT.respondent_id==id) = repmat(pickTime,12,1);
    end

% Cleanig step: 3, Exclude 'abstained': anyone averaged a rating <=3
    for id = resID
    nAbstained =[];    
    nAabstained = mean(Data_MT.rating_based(Data_MT.respondent_id==id))>3;
    Data_MT.pickPositive(Data_MT.respondent_id==id) = repmat(nAabstained,12,1);
    end

% Cleaning step: 4, Exclude odd repetitive respondents
Odd = [];
for id = resID
    Y = [Data_MT.rating_based(Data_MT.respondent_id==id)];
    y1 = Y(1:2:12);
    y2 = Y(2:2:12);
    if (length(unique(y1))==1 & length(unique(y2))==1 ) | length(unique(Y))==1, Odd = [Odd;id]; end
end
Data_MT.PicknRep(~ismember(Data_MT.respondent_id,Odd),:)=1;  

% Cleaning step: 5, exclude respondents with rating dispersions of 1
Fair = [];
for id = resID
    Y = [Data_MT.rating_based(Data_MT.respondent_id==id)];
    y1 = Y(1:2:12);
    y2 = Y(2:2:12);
    if any(ismember(unique(abs(y1-y2)),[1,2]) == 0), Fair = [Fair;id]; end
end
Data_MT.PickFair(ismember(Data_MT.respondent_id,Fair),:)=1;  


% Cleaning step: 6, Exclude uninformed 5 (4,5,6 all the time)>>> Massimo
Uninformed5 = [];
for id = resID
    Y = [Data_MT.rating_based(Data_MT.respondent_id==id)];

    if prod(ismember(unique(Y),[4,5,6]))==1, Uninformed5 = [Uninformed5;id]; end
end
Data_MT.PickInformed(~ismember(Data_MT.respondent_id,Uninformed5),:)=1;  


% Cleaning step: 7, Exclude respondents those who responded 5 more than 8
% times
Les5 = [];
for id = resID
    Y = [Data_MT.rating_based(Data_MT.respondent_id==id)];
    if sum(Y==5)<=4, Les5 = [Les5;id]; end
end
Data_MT.PickLes5(ismember(Data_MT.respondent_id,Les5),:)=1;  


% Cleaning step: 8, Exclude 'None' from choice for the moment
Data_MT.PickYN(Data_MT.choice_based~="None",:) = 1;

% Further steps

%% Applying cleaning steps 1:8 
 
% none is not excluded
            Data_ynn = Data_MT(...
                                Data_MT.pickSex ...
                              & Data_MT.pickInLength ...
                              & Data_MT.pickPositive ...
                              & Data_MT.PicknRep ...
                              & Data_MT.PickFair ...
                              & Data_MT.PickLes5 ...
                              & Data_MT.PickInformed...
                              ,:);

 
% none is excluded
            Data_yn = Data_MT(...
                                Data_MT.pickSex ...
                              & Data_MT.pickInLength ...
                              & Data_MT.pickPositive ...
                              & Data_MT.PicknRep ...
                              & Data_MT.PickFair ...                              
                              & Data_MT.PickInformed...
                              & Data_MT.PickLes5...
                              & Data_MT.PickYN ...
                              ,:);


%******************** Going forward with Data_yn**********************

Data = Data_yn;

%% Applying different rating-choice combinations to the whole dataset

% Main Method 1: using choice as it is for 'Like' variable
        % Data.Like = Data.choice_based;
        
% Main Method 2: using rating below lb and above ub to replace choice for 'Like' variable

        ub1 = 7;
        lb1 = 3;

        Data.Like = Data.choice_based;
        Data.Like(Data.rating_based<lb1 & ismember(Data.Like, 'Yes')) = {'No'};
        Data.Like(Data.rating_based>ub1 & ismember(Data.Like, 'No')) = {'Yes'};

% Main Method 2.1: using both ratings below 4 --> 'NO' and above 6 --> 'Yes' to replace choice for 'Like' variable

        ub2 = 7;
        lb2 = 3;

        for ob = 1:2:height(Data)

        y1 = Data.rating_based(ob);
        y2 = Data.rating_based(ob+1);

        if y1<lb2 & y2<lb2, Data.Like(ob)={'No'};Data.Like(ob+1)={'No'}; end
        if y1>ub2 & y2>ub2, Data.Like(ob)={'Yes'};Data.Like(ob+1)={'Yes'}; end   

        end

%% Check data balance       
        Data.BinaryLike(ismember(Data.Like, 'Yes')) = 1;
        Data.BinaryLike(ismember(Data.Like, 'No')) = 0;

        CountYes = sum(Data.BinaryLike); % Sum of Like column
        CountNo = length(Data.BinaryLike) - CountYes; % Remaining count
        fprintf(['Check Balance:  Count Yes = %d\n' ...
                 '                Count No  = %d\n'], CountYes, CountNo);

% Table to analyse

        Data = Data(:,{'att1_storagematerial_district','att2_ownership_district','att3_investmentcost_district','att4_energybill_district',...
            'att5_selfsufficiency_district','att6_size_district','att7_envimpact_district','att8_doubleuse_district','att9_politicalprocess_district','att10_position_district',...
            'sex','age','CAge','language','choice_based','rating_based','Like','BinaryLike'}); % stes_knowledge is omitted due to NaN

% Loop through all variables and convert to categorical, except continuous
            varNames = Data.Properties.VariableNames;
            
            for i = 1:numel(varNames)
                if ~strcmp(varNames{i}, {'age','att2_ownership_district','att3_investmentcost_district','att4_energybill_district',...
            'att5_selfsufficiency_district','att6_size_district','att7_envimpact_district','rating_based','BinaryLike'}) % Skip the numerical variable
                    Data.(varNames{i}) = categorical(Data.(varNames{i}));
                end
            end        
    
    
            LRresTab = array2table([]);


% Separate traning and testing datasets
            rng(1)
            cv = cvpartition(height(Data), 'HoldOut', 0.3); % 70% training, 30% test
            trainData = Data(training(cv), :);
            testData = Data(test(cv), :);             
             
            predictorNames = {'att1_storagematerial_district','att2_ownership_district','att3_investmentcost_district','att4_energybill_district',...
            'att5_selfsufficiency_district','att6_size_district','att7_envimpact_district','att8_doubleuse_district','att9_politicalprocess_district','att10_position_district'}; % Tech only 
             
            XTest = testData(:, predictorNames);
            % XTest.intercept(:,:) = 1;
            YTest = testData{:, 'Like'}; % True labels for the test set
            
            X = trainData(:, predictorNames);
            % X.intercept(:,:)=1;
            Y = trainData{:,'Like'};


            %% Logistic Regression
            logisticModel = fitglm(X, Y, 'Distribution', 'binomial', 'Link', 'logit');

            Results = array2table([]);
            Results.Original = YTest;
            
            Results.LRLabels(predict(logisticModel, XTest)>0.5)={'Yes'};
            Results.LRLabels(predict(logisticModel, XTest)<=0.5)={'No'};
            Results.LRLabels = categorical(Results.LRLabels);
            Results.LRSimilarity = Results.LRLabels==Results.Original;
            
            LRCountTP = sum(Results.Original=="Yes" & Results.LRSimilarity==1); 
            LRCountFN = sum(Results.Original=="Yes" & Results.LRSimilarity==0); 
            LRCountFP = sum(Results.Original=="No" & Results.LRSimilarity==0); 
            LRCountTN = sum(Results.Original=="No" & Results.LRSimilarity==1);

            LRresTab.Cat =  {"All"};
            LRresTab.SubCat =  {"Tech only"};
            LRresTab.YES = CountYes;
            LRresTab.NO = CountNo;
            LRresTab.Length = height(Data);
            LRresTab.TP = LRCountTP;
            LRresTab.TN = LRCountTN;
            LRresTab.FP = LRCountFP;
            LRresTab.FN = LRCountFN;
            LRresTab.Accuracy =   (LRCountTP+LRCountTN)./sum([LRCountTP,LRCountFN,LRCountFP,LRCountTN]);
            
            
            Accuracy_LR =   (LRCountTP+LRCountTN)./sum([LRCountTP,LRCountFN,LRCountFP,LRCountTN]);
           

            Results = [];

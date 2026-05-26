% Description 
% SFH dataset + 8 cleaning steps + 2 treatment methods applied to 'Choice' based on rating --> renamed as 'Like'

clearvars
close all

DATA_SFH = readtable('conjoint_selected_attributes_SFH.csv');
VariableHeadings = readtable('Variables_META_DATA.xlsx');

%% Selecting variables for SFH Analysis
Data_SFH = DATA_SFH(:,{'respondent_id','sample','task','concept','age','language','sex',...
    'interviewLength','att1_storagematerial_sfh','att2_investmentcost_sfh','att3_energybill_sfh',...
    'att4_selfsufficiency_sfh','att5_size_sfh','att6_envimpact_sfh','att7_doubleuse_sfh','choice_based','rating_based'});

%% Converting categorical to numerical where possible

% Investment Cost
Data_SFH.att2_investmentcost_sfh(Data_SFH.att2_investmentcost_sfh==1) = 10; % converted to kCHF
Data_SFH.att2_investmentcost_sfh(Data_SFH.att2_investmentcost_sfh==2) = 20;
Data_SFH.att2_investmentcost_sfh(Data_SFH.att2_investmentcost_sfh==3) = 40;
Data_SFH.att2_investmentcost_sfh(Data_SFH.att2_investmentcost_sfh==4) = 80;

% Energy Bill
Data_SFH.att3_energybill_sfh(Data_SFH.att3_energybill_sfh==1) = 100;
Data_SFH.att3_energybill_sfh(Data_SFH.att3_energybill_sfh==2) = 0;
Data_SFH.att3_energybill_sfh(Data_SFH.att3_energybill_sfh==3) = -200;
Data_SFH.att3_energybill_sfh(Data_SFH.att3_energybill_sfh==4) = -400;
Data_SFH.att3_energybill_sfh(Data_SFH.att3_energybill_sfh==5) = -800;

% Self Sufficiency
Data_SFH.att4_selfsufficiency_sfh(Data_SFH.att4_selfsufficiency_sfh==1) = 40;
Data_SFH.att4_selfsufficiency_sfh(Data_SFH.att4_selfsufficiency_sfh==2) = 60;
Data_SFH.att4_selfsufficiency_sfh(Data_SFH.att4_selfsufficiency_sfh==3) = 80;
Data_SFH.att4_selfsufficiency_sfh(Data_SFH.att4_selfsufficiency_sfh==4) = 100;

% Adding under/above variable as a new attribute
Data_SFH.att8_position_sfh(ismember(Data_SFH.att5_size_sfh,[1,2,4,5])) = 1; % Above
Data_SFH.att8_position_sfh(ismember(Data_SFH.att5_size_sfh,[3,6,7])) = 2;   % Below

% Size
Data_SFH.att5_size_SFH=Data_SFH.att5_size_sfh;
Data_SFH.att5_size_SFH(Data_SFH.att5_size_sfh==1) = 5;
Data_SFH.att5_size_SFH(ismember(Data_SFH.att5_size_sfh,[2,3])) = 10;
Data_SFH.att5_size_SFH(Data_SFH.att5_size_sfh==4) = 20;
Data_SFH.att5_size_SFH(Data_SFH.att5_size_sfh==5) = 50;
Data_SFH.att5_size_SFH(Data_SFH.att5_size_sfh==6) = 100;
Data_SFH.att5_size_SFH(Data_SFH.att5_size_sfh==7) = 1000;
%%
Data_SFH.att5_size_sfh = [];
Data_SFH = renamevars(Data_SFH, "att5_size_SFH", "att5_size_sfh");

%%
% Env. Impact
Data_SFH.att6_envimpact_sfh(Data_SFH.att6_envimpact_sfh==1) = 5;
Data_SFH.att6_envimpact_sfh(Data_SFH.att6_envimpact_sfh==2) = 10;
Data_SFH.att6_envimpact_sfh(Data_SFH.att6_envimpact_sfh==3) = 20;
Data_SFH.att6_envimpact_sfh(Data_SFH.att6_envimpact_sfh==4) = 50;

%% Converting numerical categories to strings

% Storage Material
Data_SFH.att1_storagematerial_sfh = string(Data_SFH.att1_storagematerial_sfh);
    Data_SFH.att1_storagematerial_sfh(Data_SFH.att1_storagematerial_sfh=="1") = "water";
    Data_SFH.att1_storagematerial_sfh(Data_SFH.att1_storagematerial_sfh=="2") = "ice";
    Data_SFH.att1_storagematerial_sfh(Data_SFH.att1_storagematerial_sfh=="3") = "salt";
    Data_SFH.att1_storagematerial_sfh(Data_SFH.att1_storagematerial_sfh=="4") = "wax";
    Data_SFH.att1_storagematerial_sfh(Data_SFH.att1_storagematerial_sfh=="5") = "chemical";
    Data_SFH.att1_storagematerial_sfh(Data_SFH.att1_storagematerial_sfh=="6") = "borehole";    

 % Position
Data_SFH.att8_position_sfh = string(Data_SFH.att8_position_sfh);
    Data_SFH.att8_position_sfh(Data_SFH.att8_position_sfh=="1") = "A";
    Data_SFH.att8_position_sfh(Data_SFH.att8_position_sfh=="2") = "B";

 % Double Use
Data_SFH.att7_doubleuse_sfh = string(Data_SFH.att7_doubleuse_sfh);
    Data_SFH.att7_doubleuse_sfh(Data_SFH.att7_doubleuse_sfh=="1") = "S";
    Data_SFH.att7_doubleuse_sfh(Data_SFH.att7_doubleuse_sfh=="2") = "D";  

 % Regroup age by categories: 1: <30 ,2: 30-50, 3: 50-70, 4: >70

Data_SFH.CAge(Data_SFH.age<30)="young";
Data_SFH.CAge(Data_SFH.age>=30 & Data_SFH.age<50)="middle";
Data_SFH.CAge(Data_SFH.age>=50 & Data_SFH.age<70)="senior";
Data_SFH.CAge(Data_SFH.age>=70)="old";


%% Selecting variables for master table

Data_MT = Data_SFH(:,{'respondent_id','sample','task','concept','age','CAge','language','sex',...
    'interviewLength','att1_storagematerial_sfh','att2_investmentcost_sfh','att3_energybill_sfh',...
    'att4_selfsufficiency_sfh','att5_size_sfh','att6_envimpact_sfh','att7_doubleuse_sfh','att8_position_sfh','choice_based','rating_based'});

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

% % Table to analyse
        Data = Data(:,{'att1_storagematerial_sfh','att2_investmentcost_sfh','att3_energybill_sfh',...
            'att4_selfsufficiency_sfh','att5_size_sfh','att6_envimpact_sfh','att7_doubleuse_sfh','att8_position_sfh',...
            'sex','age','CAge','language','choice_based','rating_based','Like','BinaryLike'}); % stes_knowledge is omitted due to NaN


% Loop through all variables and convert to categorical, except continuous
            varNames = Data.Properties.VariableNames;
            
            for i = 1:numel(varNames)
                if ~strcmp(varNames{i}, {'age','att2_investmentcost_sfh','att3_energybill_sfh','att4_selfsufficiency_sfh','att5_size_sfh',...
                        'att6_envimpact_sfh','rating_based','BinaryLike'}) % Skip the numerical variable
                    Data.(varNames{i}) = categorical(Data.(varNames{i}));
                end
            end        
    
    
            LRresTab = array2table([]);


% Separate traning and testing datasets
            rng(1)
            cv = cvpartition(height(Data), 'HoldOut', 0.3); % 70% training, 30% test
            trainData = Data(training(cv), :);
            testData = Data(test(cv), :);             
             
            predictorNames = {'att1_storagematerial_sfh','att2_investmentcost_sfh','att3_energybill_sfh',...
            'att4_selfsufficiency_sfh','att5_size_sfh','att6_envimpact_sfh','att7_doubleuse_sfh','att8_position_sfh'}; % Tech only 
             
            XTest = testData(:, predictorNames);
            % XTest.intercept(:,:) = 1;
            YTest = testData{:, 'Like'}; % True labels for the test set
            
            X = trainData(:, predictorNames);
            % X.intercept(:,:)=1;
            Y = trainData{:,'Like'};


            %% Logistic Regression
            logisticModel = fitglm(X, Y,'Distribution', 'binomial', 'Link', 'logit');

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

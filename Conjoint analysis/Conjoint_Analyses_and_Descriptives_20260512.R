#### Enhancing the models – Integrating Social Acceptance into Energy Technology Assessment ####
# R-script to reproduce the conjoint analyses (inc. robustness checks) + sample descriptives 
# 11.05.2026
# R Version 4.6.0

# Additional materials provided:
# - Reduced data for the SFH 
# - Reduced data for the district 
# - Overview of variables used for the conjnoint analyses and sample descriptives

# Outline of this R-script
# 1. ENV PREP
# 2. DATA PREP
# 3. CONJOINT ANALYSES
# 4. DIAGNOSTICS
# 5. SAMPLE DESCRIPTIVES

#### 1. ENV PREP ####

# Note: install package cregg directly from cran archive via install.packages("https://cran.r-project.org/src/contrib/Archive/cregg/cregg_0.4.0.tar.gz", repos = NULL, type  = "source")

library(cregg)
library(ggplot2)
library(dplyr)
library(patchwork)
library(vtable)

# setwd()

#### 2. DATA PREP ####
#### sfh ####
# load the data
data_sfh <- read.csv("Reduced_dataset_SFH.csv",
                     sep              = ";",
                     header           = TRUE,
                     stringsAsFactors = FALSE,
                     encoding         = "UTF-8")

# prepare socio-demographic variables for sample descriptives 
data_sfh$age      <- as.numeric(data_sfh$age)

data_sfh$language <- factor(data_sfh$language,
                            levels = c("Deutsch", "Français", "Italiano"),
                            labels = c("German", "French", "Italian"))

data_sfh$sex      <- factor(data_sfh$sex,
                            levels = c("Männlich", "Weiblich", "Nicht binär"),
                            labels = c("male", "female", "non-binary"))


# prepare DV
data_sfh$choice_based <- ifelse(data_sfh$choice_based == "Yes", 1L, 0L)

# prepare IVs - the attributes
data_sfh$att1_storagematerial_sfh <- factor(
  data_sfh$att1_storagematerial_sfh,
  levels = c("chemical", "wax", "salt", "ice", "borehole", "water"),
  labels = c("Chemical", "Wax", "Salt", "Ice", "Borehole", "Water"))

data_sfh$att2_investmentcost_sfh <- factor(
  data_sfh$att2_investmentcost_sfh,
  levels = c("80", "40", "20", "10"),
  labels = c("CHF 80k", "CHF 40k", "CHF 20k", "CHF 10k"))

data_sfh$att3_energybill_sfh <- factor(
  data_sfh$att3_energybill_sfh,
  levels = c("100", "0", "-200", "-400", "-800"),
  labels = c("CHF +100", "CHF 0", "CHF -200", "CHF -400", "CHF -800"))

data_sfh$att4_selfsufficiency_sfh <- factor(
  data_sfh$att4_selfsufficiency_sfh,
  levels = c("40", "60", "80", "100"),
  labels = c("40%", "60%", "80%", "100%"))

# combine size and place back together, as they were separated for the optimisation model
# att8_position_sfh: A = aboveground, B = belowground
data_sfh <- data_sfh %>%
  mutate(att5_size_place_sfh = case_when(
    att8_position_sfh == "A" ~ paste0(att5_size_sfh, " m3"),
    att8_position_sfh != "A" ~ paste0(att5_size_sfh, " m3 (below)")),
    att5_size_place_sfh = factor(att5_size_place_sfh,
                                 levels = c(
                                   "1000 m3 (below)",
                                   "100 m3 (below)",
                                   "10 m3 (below)",
                                   "50 m3",
                                   "20 m3",
                                   "10 m3",
                                   "5 m3")))

table(data_sfh$att5_size_place_sfh)

data_sfh$att6_envimpact_sfh <- factor(
  data_sfh$att6_envimpact_sfh,
  levels = c("50", "20", "10", "5"),
  labels = c("50 yrs", "20 yrs", "10 yrs", "5 yrs"))

data_sfh$att7_doubleuse_sfh <- factor(
  data_sfh$att7_doubleuse_sfh,
  levels = c("S", "D"),
  labels = c("Single use", "Double use"))


# set attribute lables
attr(data_sfh$att1_storagematerial_sfh, "label") <- "Storage\nmaterial"
attr(data_sfh$att2_investmentcost_sfh,  "label") <- "Invest.\ncosts"
attr(data_sfh$att3_energybill_sfh,      "label") <- "Energy\nbill"
attr(data_sfh$att4_selfsufficiency_sfh, "label") <- "Self-\nsuff."
attr(data_sfh$att5_size_place_sfh,      "label") <- "Size &\nplacement"
attr(data_sfh$att6_envimpact_sfh,       "label") <- "Env.\noffset"
attr(data_sfh$att7_doubleuse_sfh,       "label") <- "Use"

# prepare variables for diagnostics: sample, task, profile (concept)
data_sfh$Sample <- factor(data_sfh$sample,
                          levels = c("Fresh", "Old"),
                          labels = c("1", "2"))

data_sfh$Task <- as.factor(data_sfh$task)

data_sfh$Profile <- factor(
  as.character(data_sfh$concept),
  levels = c("1", "2"),
  labels = c("left", "right"))


#### district ####
data_district <- read.csv("Reduced_dataset_District.csv",
                          sep              = ";",
                          header           = TRUE,
                          stringsAsFactors = FALSE,
                          encoding         = "UTF-8")

# prepare socio-demographic variables for sample descriptives 
data_district$age      <- as.numeric(data_district$age)

data_district$language <- factor(data_district$language,
                                 levels = c("Deutsch", "Français", "Italiano"),
                                 labels = c("German", "French", "Italian"))

data_district$sex      <- factor(data_district$sex,
                                 levels = c("Männlich", "Weiblich", "Nicht binär"),
                                 labels = c("male", "female", "non-binary"))


# prepare DV
data_district$choice_based <- ifelse(data_district$choice_based == "Yes", 1L, 0L)

# prepare IVs - the attributes
data_district$att1_storagematerial_district <- factor(
  data_district$att1_storagematerial_district,
  levels = c("chemical", "wax", "salt", "ice", "borehole", "water"),
  labels = c("Chemical", "Wax", "Salt", "Ice", "Borehole", "Water"))

data_district$att2_ownership_district <- factor(
  data_district$att2_ownership_district,
  levels = c("0", "30", "70", "100"),
  labels = c("0% public", "30% public", "70% public", "100% public"))

data_district$att3_investmentcost_district <- factor(
  as.character(data_district$att3_investmentcost_district),
  levels = c("30", "10", "3", "1", "0.5"),
  labels = c("CHF 30m", "CHF 10m", "CHF 3m", "CHF 1m", "CHF 0.5m"))

data_district$att4_energybill_district <- factor(
  as.character(data_district$att4_energybill_district),
  levels = c("200", "50", "0", "-50", "-200"),
  labels = c("CHF +200", "CHF +50", "CHF 0", "CHF -50", "CHF -200"))

data_district$att5_selfsufficiency_district <- factor(
  data_district$att5_selfsufficiency_district,
  levels = c("40", "60", "80", "100"),
  labels = c("40%", "60%", "80%", "100%"))

# combine size and placement back together as they were separated for the optimisation model
# att10_position_district: A = aboveground, B = belowground
data_district <- data_district %>%
  mutate(att6_size_place_district = case_when(
      att10_position_district == "A" ~ paste0(att6_size_district, " m3"),
      att10_position_district != "A" ~ paste0(att6_size_district, " m3 (below)")),
    att6_size_place_district = factor(att6_size_place_district,
      levels = c(
        "125 m3 (below)",
        "50 m3 (below)",
        "25 m3 (below)",
        "10 m3 (below)",
        "5 m3 (below)",
        "1 m3 (below)",
        "25 m3",
        "12.5 m3",
        "10 m3",
        "2.5 m3",
        "5 m3",
        "1 m3"),
      labels = c(
        "125'000 m3 (below)",
        "50'000 m3 (below)",
        "25'000 m3 (below)",
        "10'000 m3 (below)",
        "5'000 m3 (below)",
        "1'000 m3 (below)",
        "25'000 m3",
        "12'500 m3",
        "10'000 m3",
        "5'000 m3",
        "2'500 m3",
        "1'000 m3")))

data_district$att7_envimpact_district <- factor(
  data_district$att7_envimpact_district,
  levels = c("50", "20", "10", "5"),
  labels = c("50 yrs", "20 yrs", "10 yrs", "5 yrs"))

data_district$att8_doubleuse_district <- factor(
  data_district$att8_doubleuse_district,
  levels = c("S", "D"),
  labels = c("Single use", "Double use"))

data_district$att9_politicalprocess_district <- factor(
  data_district$att9_politicalprocess_district,
  levels = c("MA", "MP", "CM", "CV"),
  labels = c("Administration", "Parliament", "Communal assembly", "Popular vote"))

# set attribute labels
attr(data_district$att1_storagematerial_district,  "label") <- "Storage\nmaterial"
attr(data_district$att2_ownership_district,        "label") <- "Owner"
attr(data_district$att3_investmentcost_district,   "label") <- "Invest.\ncosts"
attr(data_district$att4_energybill_district,       "label") <- "Energy \nbill"
attr(data_district$att5_selfsufficiency_district,  "label") <- "Self- \nsuff."
attr(data_district$att6_size_place_district,       "label") <- "Size &\nplacement"
attr(data_district$att7_envimpact_district,        "label") <- "Env.\noffset"
attr(data_district$att8_doubleuse_district,        "label") <- "Use"
attr(data_district$att9_politicalprocess_district, "label") <- "Political\nprocess"

# prepare variables for diagnostics: sample, task, profile (concept)
data_district$Sample <- factor(data_district$sample,
                               levels = c("Fresh", "Old"),
                               labels = c("1", "2"))

data_district$Task <- as.factor(data_district$task)

data_district$Profile <- factor(
  as.character(data_district$concept),
  levels = c("1", "2"),
  labels = c("left", "right"))

#### 3. ANALYSES ####

#### 3.1 MARGINAL MEANS (CHOICE) ####

#### sfh ####
mm_sfh <- cj(
  data     = data_sfh,
  formula  = choice_based ~
    att1_storagematerial_sfh +
    att2_investmentcost_sfh  +
    att3_energybill_sfh      +
    att4_selfsufficiency_sfh +
    att5_size_place_sfh      +
    att6_envimpact_sfh       +
    att7_doubleuse_sfh,                 # with or without specifying the restrictions as: att1_storagematerial_sfh*att5_size_place_sfh; output is the same, as the design is deterministic anyways
  id       = ~ respondent_id,
  estimate = "mm")

print(mm_sfh)

mm_sfh_plot <- plot(mm_sfh,
                    main            = "Single-family house – Marginal Means",
                    xlab            = "Marginal Mean (Pr(Choice))",
                    feature_headers = FALSE,
                    vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "none",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_sfh_plot

#### district ####
mm_district <- cj(
  data     = data_district,
  formula  = choice_based ~
    att1_storagematerial_district +
    att2_ownership_district       +
    att3_investmentcost_district  +
    att4_energybill_district      +
    att5_selfsufficiency_district +
    att6_size_place_district      +
    att7_envimpact_district       +
    att8_doubleuse_district       +
    att9_politicalprocess_district +
    att1_storagematerial_district * att6_size_place_district,    # specify the restrictions between these two attributes with the interaction; cj takes this into account via a *
  id       = ~ respondent_id,
  estimate = "mm")

print(mm_district)

mm_district_plot <- plot(mm_district,
                         main            = "District – Marginal Means",
                         xlab            = "Marginal Mean (Pr(Choice))",
                         feature_headers = FALSE,
                         vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "none",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_district_plot

#### combined plot: marginal means of choice for sfh and district ####
combined_mm <- (mm_sfh_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) +
  (mm_district_plot + ggtitle("District level") + theme(title = element_text(size = 8))) +
  plot_layout(ncol = 2) +
  plot_annotation(tag_levels = "A")

combined_mm

ggsave("combined_mm.png",
       plot   = combined_mm,
       width  = 240,
       height = 220,
       units  = "mm",
       dpi    = 300,
       bg     = "white")


#### 3.2 AMCE (CHOICE) ####

#### sfh ####
amce_sfh_choice <- cj(
  data          = data_sfh,
  formula       = choice_based ~
    att1_storagematerial_sfh +
    att2_investmentcost_sfh  +
    att3_energybill_sfh      +
    att4_selfsufficiency_sfh +
    att5_size_place_sfh      +
    att6_envimpact_sfh       +
    att7_doubleuse_sfh,                     # with or without specifying the restrictions as: att1_storagematerial_sfh*att5_size_place_sfh; output is the same, as the design is deterministic anyways
  id            = ~ respondent_id,
  estimate      = "amce")

print(amce_sfh_choice)

amce_sfh_plot <- plot(amce_sfh_choice,
                      main            = "Single-family house",
                      xlab            = "Change in Pr(Choice)",
                      feature_headers = FALSE) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "none",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

amce_sfh_plot

#### district ####
amce_district_choice <- cj(
  data     = data_district,
  formula  = choice_based ~
    att1_storagematerial_district +
    att2_ownership_district       +
    att3_investmentcost_district  +
    att4_energybill_district      +
    att5_selfsufficiency_district +
    att6_size_place_district      +
    att7_envimpact_district       +
    att8_doubleuse_district       +
    att9_politicalprocess_district + 
    att1_storagematerial_district*att6_size_place_district,   # specify the restrictions between these two attributes with the interaction; cj takes this into account via a *
  id       = ~ respondent_id,
  estimate = "amce")

print(amce_district_choice)

amce_district_plot <- plot(amce_district_choice,
                           main            = "District",
                           xlab            = "Change in Pr(Choice)",
                           feature_headers = FALSE) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "none",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

amce_district_plot

#### combined plot: amce of choice for sfh and district ####
combined_amce <- (amce_sfh_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) +
  (amce_district_plot + ggtitle("District level") + theme(title = element_text(size = 8))) +
  plot_layout(ncol = 2) +
  plot_annotation(tag_levels = "A")

combined_amce

ggsave("combined_amce.png",
       plot   = combined_amce,
       width  = 240,
       height = 240,
       units  = "mm",
       dpi    = 300,
       bg     = "white")


#### 3.3 MARGINAL MEANS (RATING) ####

#### sfh ####
mm_sfh_rating <- cj(
  data     = data_sfh,
  formula  = rating_based ~
    att1_storagematerial_sfh +
    att2_investmentcost_sfh  +
    att3_energybill_sfh      +
    att4_selfsufficiency_sfh +
    att5_size_place_sfh      +
    att6_envimpact_sfh       +
    att7_doubleuse_sfh,
  id       = ~ respondent_id,
  estimate = "mm")

print(mm_sfh_rating)

mm_sfh_rating_plot <- plot(mm_sfh_rating,
                           main            = "Single-family house – Marginal Means",
                           feature_headers = FALSE) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "none",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5) +
  geom_vline(xintercept = 5, linetype = "dashed", color = "grey40") +
  labs(x = "Marginal Mean (Rating)")

mm_sfh_rating_plot

#### district ####
mm_district_rating <- cj(
  data     = data_district,
  formula  = rating_based ~
    att1_storagematerial_district +
    att2_ownership_district       +
    att3_investmentcost_district  +
    att4_energybill_district      +
    att5_selfsufficiency_district +
    att6_size_place_district      +
    att7_envimpact_district       +
    att8_doubleuse_district       +
    att9_politicalprocess_district,
  id       = ~ respondent_id,
  estimate = "mm")

print(mm_district_rating)

mm_district_rating_plot <- plot(mm_district_rating,
                                main            = "District – Marginal Means",
                                feature_headers = FALSE) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "none",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5) +
  geom_vline(xintercept = 5, linetype = "dashed", color = "grey40") +
  labs(x = "Marginal Mean (Rating)")

mm_district_rating_plot

#### combined plot: marginal means of rating for sfh and district####
combined_mm_rating_plot <- (mm_sfh_rating_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) + 
  (mm_district_rating_plot + ggtitle("District level") +  theme(title = element_text(size = 8))) +
  plot_layout(ncol = 2) +
  plot_annotation(tag_levels = "A")

combined_mm_rating_plot

ggsave("combined_mm_rating.png",
       plot   = combined_mm_rating_plot,
       width  = 240,
       height = 240,
       units  = "mm",
       dpi    = 300, 
       bg = "white")


#### 4. DIAGNOSTICS ####

#### 4.1 MARGINAL MEANS BY SAMPLE ####
# verify that choice does not sig. differ by sample

#### sfh ####
mm_sfh_by_sample <- cj(
  data     = data_sfh,
  formula  = choice_based ~
    att1_storagematerial_sfh +
    att2_investmentcost_sfh  +
    att3_energybill_sfh      +
    att4_selfsufficiency_sfh +
    att5_size_place_sfh      +
    att6_envimpact_sfh       +
    att7_doubleuse_sfh,
  id       = ~ respondent_id,
  estimate = "mm",
  by       = ~ Sample)

mm_sfh_by_sample_plot <- plot(mm_sfh_by_sample,
                              group           = "Sample",
                              main            = "Single-family house – by Sample Group",
                              xlab            = "Marginal Mean (Pr(Choice))",
                              feature_headers = FALSE,
                              vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "right",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_sfh_by_sample_plot

#### district ####
mm_district_by_sample <- cj(
  data     = data_district,
  formula  = choice_based ~
    att1_storagematerial_district +
    att2_ownership_district       +
    att3_investmentcost_district  +
    att4_energybill_district      +
    att5_selfsufficiency_district +
    att6_size_place_district      +
    att7_envimpact_district       +
    att8_doubleuse_district       +
    att9_politicalprocess_district,
  id       = ~ respondent_id,
  estimate = "mm",
  by       = ~ Sample)

mm_district_by_sample_plot <- plot(mm_district_by_sample,
                                   group           = "Sample",
                                   main            = "District – by Sample Group",
                                   xlab            = "Marginal Mean (Pr(Choice))",
                                   feature_headers = FALSE,
                                   vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "right",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_district_by_sample_plot

#### combined plot: marginal means of choice by sample for sfh and district ####
combined_mm_by_sample_plot <- (mm_sfh_by_sample_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) +
  (mm_district_by_sample_plot + ggtitle("District level") + theme(title = element_text(size = 8))) +
  plot_layout(ncol = 2, guides = "collect") +
  plot_annotation(tag_levels = "A") &
  theme(legend.position = "right")

combined_mm_by_sample_plot

ggsave("combined_mm_by_sample.png",
       plot   = combined_mm_by_sample_plot,
       width  = 240,
       height = 240,
       units  = "mm",
       dpi    = 300,
       bg     = "white")


#### 4.2 MARGINAL MEANS BY TASK (RESPONDENT FATIGUE) ####
# verify that number of tasks did not affect choice (e.g., consistent attribute effects from first to last choice task)

#### sfh #### 
mm_sfh_by_task <- cj(
  data     = data_sfh,
  formula  = choice_based ~
    att1_storagematerial_sfh +
    att2_investmentcost_sfh  +
    att3_energybill_sfh      +
    att4_selfsufficiency_sfh +
    att5_size_place_sfh      +
    att6_envimpact_sfh       +
    att7_doubleuse_sfh,
  id       = ~ respondent_id,
  estimate = "mm",
  by       = ~ Task)

mm_sfh_by_task_plot <- plot(mm_sfh_by_task,
                            group           = "Task",
                            main            = "Single-family house – by task",
                            xlab            = "Marginal Mean (Pr(Choice))",
                            feature_headers = FALSE,
                            vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "right",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_sfh_by_task_plot

#### district ####
mm_district_by_task <- cj(
  data     = data_district,
  formula  = choice_based ~
    att1_storagematerial_district +
    att2_ownership_district       +
    att3_investmentcost_district  +
    att4_energybill_district      +
    att5_selfsufficiency_district +
    att6_size_place_district      +
    att7_envimpact_district       +
    att8_doubleuse_district       +
    att9_politicalprocess_district,
  id       = ~ respondent_id,
  estimate = "mm",
  by       = ~ Task)

mm_district_by_task_plot <- plot(mm_district_by_task,
                                 group           = "Task",
                                 main            = "District – by task",
                                 xlab            = "Marginal Mean (Pr(Choice))",
                                 feature_headers = FALSE,
                                 vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "right",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_district_by_task_plot

#### combined plot: marginal means of choice by task (1 to 6) for sfh and district ####
combined_mm_by_task_plot <- (mm_sfh_by_task_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) +
  (mm_district_by_task_plot + ggtitle("District level") + theme(title = element_text(size = 8))) +
  plot_layout(ncol = 2, guides = "collect") +
  plot_annotation(tag_levels = "A") &
  theme(legend.position = "right")

combined_mm_by_task_plot

ggsave("combined_mm_by_task.png",
       plot   = combined_mm_by_task_plot,
       width  = 240,
       height = 340,
       units  = "mm",
       dpi    = 300,
       bg     = "white")


#### 4.3 MARGINAL MEANS BY PROFILE ORDER (LEFT-RIGHT) ####
# verify that profile order did not affect choice (i.e., whether a profile was displayed on the right or left side of the table)

#### sfh ####
mm_sfh_by_profile <- cj(
  data     = data_sfh,
  formula  = choice_based ~
    att1_storagematerial_sfh +
    att2_investmentcost_sfh  +
    att3_energybill_sfh      +
    att4_selfsufficiency_sfh +
    att5_size_place_sfh      +
    att6_envimpact_sfh       +
    att7_doubleuse_sfh,
  id       = ~ respondent_id,
  estimate = "mm",
  by       = ~ Profile)

mm_sfh_by_profile_plot <- plot(mm_sfh_by_profile,
                               group           = "Profile",
                               main            = "Single-family house – by profile",
                               xlab            = "Marginal Mean (Pr(Choice))",
                               feature_headers = FALSE,
                               vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "right",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_sfh_by_profile_plot

#### district ####
mm_district_by_profile <- cj(
  data     = data_district,
  formula  = choice_based ~
    att1_storagematerial_district +
    att2_ownership_district       +
    att3_investmentcost_district  +
    att4_energybill_district      +
    att5_selfsufficiency_district +
    att6_size_place_district      +
    att7_envimpact_district       +
    att8_doubleuse_district       +
    att9_politicalprocess_district,
  id       = ~ respondent_id,
  estimate = "mm",
  by       = ~ Profile)

mm_district_by_profile_plot <- plot(mm_district_by_profile,
                                    group           = "Profile",
                                    main            = "District – by profile",
                                    xlab            = "Marginal Mean (Pr(Choice))",
                                    feature_headers = FALSE,
                                    vline           = 0.5) +
  theme_minimal() +
  theme(plot.margin     = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        legend.position = "right",
        strip.placement = "outside",
        strip.text.y    = element_text(face = "bold")) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y") +
  scale_color_viridis_d(option = "D", end = 0.5)

mm_district_by_profile_plot

#### combined plot:  marginal means of choice by profile for sfh and district ####
combined_mm_by_profile_plot <- (mm_sfh_by_profile_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) +
  (mm_district_by_profile_plot + ggtitle("District level") + theme(title = element_text(size = 8))) +
  plot_layout(ncol = 2, guides = "collect") +
  plot_annotation(tag_levels = "A") &
  theme(legend.position = "right")

combined_mm_by_profile_plot

ggsave("combined_mm_by_profile.png",
       plot   = combined_mm_by_profile_plot,
       width  = 240,
       height = 240,
       units  = "mm",
       dpi    = 300,
       bg     = "white")


#### 4.4 RANDOMISATION / FREQUENCY DISTRIBUTIONS ####
# verify the randomisation of the profile configuration, i.e., attributes level more or less equally often displayed

#### sfh ####
randomisation_profiles_sfh_plot <- plot(cj_freqs(data_sfh,
                                                 choice_based ~
                                                   att1_storagematerial_sfh +
                                                   att2_investmentcost_sfh  +
                                                   att3_energybill_sfh      +
                                                   att4_selfsufficiency_sfh +
                                                   att5_size_place_sfh      +
                                                   att6_envimpact_sfh       +
                                                   att7_doubleuse_sfh),
                                        feature_headers = FALSE) +
  theme_minimal() +
  theme(legend.position  = "none",
        plot.margin      = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        strip.placement  = "outside",
        strip.text.y     = element_text(face = "bold")) +
  scale_fill_viridis_d(option = "D", end = 0.8) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y")

randomisation_profiles_sfh_plot

#### district ####
randomisation_profiles_district_plot <- plot(cj_freqs(data_district,
                                                      choice_based ~
                                                        att1_storagematerial_district +
                                                        att2_ownership_district       +
                                                        att3_investmentcost_district  +
                                                        att4_energybill_district      +
                                                        att5_selfsufficiency_district +
                                                        att6_size_place_district      +
                                                        att7_envimpact_district       +
                                                        att8_doubleuse_district       +
                                                        att9_politicalprocess_district),
                                             feature_headers = FALSE) +
  theme_minimal() +
  theme(legend.position  = "none",
        plot.margin      = unit(c(0.5, 0.5, 0.5, 0), "cm"),
        strip.placement  = "outside",
        strip.text.y     = element_text(face = "bold")) +
  scale_fill_viridis_d(option = "D", end = 0.8) +
  facet_grid(feature ~ ., scales = "free", space = "free", switch = "y")

randomisation_profiles_district_plot

#### combined plot: randomisation of profiles for sfh and district ####
combined_randomisation_profiles_plot <- (randomisation_profiles_sfh_plot + ggtitle("SFH level") + theme(title = element_text(size = 8))) +
  (randomisation_profiles_district_plot + ggtitle("District level") + theme(title = element_text(size = 8))) +
  plot_annotation(tag_levels = "A")

combined_randomisation_profiles_plot

ggsave("combined_randomisation_freq.png",
       plot   = combined_randomisation_profiles_plot,
       width  = 240,
       height = 240,
       units  = "mm",
       dpi    = 300,
       bg     = "white")

#### 5. SAMPLE DESCRIPTIVES ####
# create new dataset with unique respondents / one observation per respondent 
respondents_sfh <- data_sfh %>%
  distinct(respondent_id, .keep_all = TRUE) %>%
  select(respondent_id, age, language, sex, Sample)

respondents_district <- data_district %>%
  distinct(respondent_id, .keep_all = TRUE) %>%
  select(respondent_id, age, language, sex, Sample)

nrow(respondents_sfh)
nrow(respondents_district)

# source indicator and merge
respondents_sfh$context      <- "SFH"
respondents_district$context <- "District"
respondents_all <- bind_rows(respondents_sfh, respondents_district)

# check
table(respondents_all$context)
nrow(respondents_all)

# summary table: total sample
st(respondents_all,
   vars       = c("age", "sex", "language"),
   title      = "Summary Statistics",
   digits     = 4,
   summ       = c("notNA(x)", "mean(x)"),
   summ.names = c("N", "Mean or percentage"),
   out        = "latex",
   file       = "summary_overall.tex")

# summary table by sample
st(respondents_all,
   vars       = c("age", "sex", "language"),
   group      = "Sample",
   group.test = TRUE,
   title      = "Summary Statistics by Sample",
   digits     = 4,
   summ       = c("notNA(x)", "mean(x)"),
   summ.names = c("N", "Mean or percentage"), 
   out        = "latex",
   file       = "summary_by_sample.tex")

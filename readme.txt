FIBER PHOTOMETRY TAC ANALYSIS PIPELINE
======================================

PURPOSE
This pipeline imports TDT photometry recordings, processes MED behavioral data, aligns behavioral events to the photometry clock, preprocesses GCaMP and RCaMP signals, extracts choice-specific peri-event activity, and generates compulsive vs non-compulsive summary figures.

The pipeline should be run in the order described below.

REQUIRED SOFTWARE
-----------------
- MATLAB
- Python
- TDT MATLAB SDK / TDTbin2mat
- Required MATLAB helper functions listed below

GENERAL DATA ORGANIZATION
-------------------------
The main MAVRS_data directory contains individual recording session folders named using the recording date and time, for example:

2026-07-03_09-20-48_fiberTAC_rat1

The raw session folders do not need to be manually separated into Lowest Spike, Mid Spike, or Highest Spike folders.

Test condition is determined from the date contained in each session folder name:

- Lowest Spike / 1 mm:
  - 2026-06-30
  - 2026-07-01
  - 2026-07-14
  - 2026-07-15

- Mid Spike / 0.5 mm:
  - 2026-07-02
  - 2026-07-16

- Highest Spike / 0.125 mm:
  - 2026-07-03
  - 2026-07-17

Generated choice-analysis results are saved automatically under:

MAVRS_data\Analysis_Results\Lowest_Spike
MAVRS_data\Analysis_Results\Mid_Spike
MAVRS_data\Analysis_Results\Highest_Spike

These output folders are created automatically by plotTDT_types_of_trials.m if they do not already exist.

For scripts that operate directly on raw session folders, set dataRoot to the main MAVRS_data directory or appropriate dataset directory as indicated in the script.

=========================================
STEP 1: IMPORT TDT PHOTOMETRY RECORDINGS
=========================================

SCRIPT:
batch_import_TDT.m

PURPOSE:
Imports TDT photometry data for all date-named session folders within the selected dataset directory.

INPUT:
Each session folder must contain a valid TDT recording block containing a storesListing file.

DEPENDENCIES:
- importTDT_GCaMP_RCaMP.m
- TDTbin2mat.m

These functions must be available on the MATLAB path.

RUN:
1. Set dataRoot to the desired dataset folder.
2. Confirm that the folder containing importTDT_GCaMP_RCaMP.m and TDTbin2mat.m is included using addpath.
3. Run the batch importer.

OUTPUTS:
For each successfully imported session:

    imported_photometry.mat

A dataset-level log is also created:

    TDT_import_log.csv

The log reports which sessions were successfully processed, skipped, or failed.

The imported photoData structure contains the photometry signals and associated TDT timing information required by later pipeline steps.

==================================================
STEP 2: PREPARE MED BEHAVIORAL FILES USING PYTHON
==================================================

SCRIPT:
handling.py

PURPOSE:
Processes/prepares the raw MED behavioral files for use by the MATLAB MED parsing pipeline.

RUN:
Open a terminal or command prompt and navigate to the folder containing handling.py.

Example:

    cd C:\path\to\folder

Then run:

    py handling.py 'C:\path\to\MAVRS_data'

Confirm that the expected MED output files are created before proceeding to the MATLAB parsing step.

==================================
STEP 3: PARSE MED BEHAVIORAL DATA
==================================

SCRIPT:
medparsing_batchloop.m

PURPOSE:
Parses MED behavioral data for each session, identifies valid TAC trials, and classifies choice trials as:

- tactile choice
- bar choice
- no choice
- both

Choice classifications are determined from the behavioral lick timestamps.

INPUT:
Session folders containing the MED files generated/prepared during the previous step.

DEPENDENCIES:
- TAC.m
- med_handling-master functions

The med_handling-master folder must be available on the MATLAB path.

RUN:
1. Set dataRoot to the desired dataset folder.
2. Confirm that TAC.m and the med_handling-master folder are available.
3. Run medparsing_batchloop.m.

OUTPUT:
For each successfully parsed session:

    parsed_TAC_trials.mat

This file contains cleaned trial information, MED PiSync timestamps, choice classifications, and behavioral timestamps for tactile, bar, no-choice, and both-choice trials.

=============================================
STEP 4: MERGE PHOTOMETRY AND BEHAVIORAL DATA
=============================================

SCRIPT:
merge_photometry_TAC.m

PURPOSE:
Combines the imported TDT photometry data with the parsed MED behavioral data and aligns MED PiSync timestamps to the TDT/fiber photometry clock.

INPUTS:
Each session must contain:

    imported_photometry.mat
    parsed_TAC_trials.mat

The merge step compares MED PiSync events with TDT PiSc events and calculates the MED-to-TDT clock offset.

Small mismatches between the lengths of the GCaMP, RCaMP, isosbestic, and time vectors are handled during this step by trimming all sample-by-sample vectors to the shortest length.

MED and TDT synchronization event counts must match before automatic index-by-index alignment is performed.

RUN:
1. Set dataRoot to the desired dataset folder.
2. Run merge_photometry_TAC.m.

OUTPUT:
For each successfully merged session:

    merged_photometry_TAC.mat

This file contains:
- GCaMP signal
- RCaMP signal
- isosbestic signal
- photometry time vector
- sampling rate
- aligned behavioral timestamps
- TAC trial information
- choice classifications
- MED-to-TDT synchronization information

A dataset-level merge log is also created:

    photometry_TAC_merge_log.csv

The log should be checked after each run for missing files, synchronization errors, or excluded sessions.

====================================================================
STEP 5: PREPROCESS PHOTOMETRY AND EXTRACT CHOICE-SPECIFIC ACTIVITY
====================================================================

SCRIPT:
plotTDT_types_of_trials.m

PURPOSE:
Preprocesses the merged dual-color photometry recordings and extracts GCaMP and RCaMP activity surrounding tactile-choice, bar-choice, and no-choice trials.

INPUT:
Each session must contain:

    merged_photometry_TAC.mat

DEPENDENCIES:
- preprocessFPGCaMP.m
- preprocessFPRCaMP.m
- fitGcIsoSlopes.m
- IRLS_dFF.m
- shadedErrorBar.m

RUN:
1. Set dataRoot to the main MAVRS_data directory containing the date-named session folders.
2. At the top of the script, set testToRun to ONE of:

   testToRun = "Lowest";
   testToRun = "Mid";
   testToRun = "Highest";

3. Run plotTDT_types_of_trials.m.

The script automatically selects only the session dates belonging to the selected test condition.

The three test conditions may be run simultaneously in separate MATLAB sessions if desired. 

Generated results are saved automatically to:

Analysis_Results\Lowest_Spike
Analysis_Results\Mid_Spike
Analysis_Results\Highest_Spike

CURRENT PREPROCESSING SETTINGS:
- Burn-in: 40 seconds
- Motion correction: enabled
- Number of slopes: 2
- Correction method: IRLS
- IRLS constant: 1.4

PERI-EVENT ANALYSIS WINDOW:
- 5 seconds before cue onset
- 15 seconds after cue onset

Therefore:

    -5 to +15 seconds

Choice conditions analyzed:
- TACTILE
- BAR
- NO_CHOICE

The script first extracts valid trial-level traces, then pools trials by rat. One average trace is calculated for each rat before calculating the group mean and SEM.

QUALITY CONTROL:
The analysis reports the z-score range for each recording.

If either GCaMP or RCaMP contains:

    |z-score| >= 5

the session generates a warning for manual inspection.

This warning DOES NOT automatically remove the session from the analysis.

OUTPUTS:
For each choice condition, files are saved inside the corresponding test-condition folder under Analysis_Results:

    TACTILE_GCaMP_RCaMP_subject_averages_IRLS.mat
    BAR_GCaMP_RCaMP_subject_averages_IRLS.mat
    NO_CHOICE_GCaMP_RCaMP_subject_averages_IRLS.mat

Each MAT file contains the subject-level average traces and group statistics used by the final plotting script.

Additional outputs include:

    *_rat_summary_IRLS.csv
    *_GCaMP_RCaMP_IRLS_meanSEM.fig
    *_GCaMP_RCaMP_IRLS_meanSEM.png

A dataset-level processing log is also created:

    choice_specific_GCaMP_RCaMP_analysis_log.csv

==============================================================
STEP 6: GENERATE COMPULSIVE VS NON-COMPULSIVE SUMMARY FIGURES
==============================================================

SCRIPT:
plotTDT_summary_figures.m

PURPOSE:
Loads the subject-average MAT files generated in Step 5 and compares GCaMP and RCaMP activity between compulsive and non-compulsive rats.

This script DOES NOT rerun photometry preprocessing. 

INPUTS:
The subject-average MAT files generated by plotTDT_types_of_trials.m and stored under:

Analysis_Results\Lowest_Spike
Analysis_Results\Mid_Spike
Analysis_Results\Highest_Spike

Required files within each test-condition results folder:

TACTILE_GCaMP_RCaMP_subject_averages_IRLS.mat
BAR_GCaMP_RCaMP_subject_averages_IRLS.mat
NO_CHOICE_GCaMP_RCaMP_subject_averages_IRLS.mat

DEPENDENCY:
- shadedErrorBar.m

TEST CONDITIONS:
- 1 mm     = Lowest Spike
- 0.5 mm   = Mid Spike
- 0.125 mm = Highest Spike

CURRENT COMPULSIVE RAT CLASSIFICATIONS:

1 mm / Lowest Spike:
    rat1
    rat22
    rat27
    rat38
    rat42

0.5 mm / Mid Spike:
    rat6
    rat22
    rat27
    rat38
    rat42

0.125 mm / Highest Spike:
    rat22
    rat38
    rat42

All other available rats are classified as non-compulsive for that test condition.

FIGURE ORGANIZATION:
One 3 x 2 figure is generated for each test size.

Rows:
    Row 1 = No Choice
    Row 2 = Bar Choice
    Row 3 = Tactile Choice

Columns:
    Column 1 = Non-Compulsive
    Column 2 = Compulsive

The six panels within each test-size figure use a common y-axis.

OUTPUTS:
One editable MATLAB figure and one PNG are created for each test size.

Example:

    1mm_compulsive_noncompulsive_3x2_summary.fig
    1mm_compulsive_noncompulsive_3x2_summary.png

========================
PIPELINE ORDER SUMMARY
========================

Run the pipeline in this order:

1. batch_import_TDT.m

       TDT recording --> imported_photometry.mat

2. handling.py

       raw MED behavioral data --> prepared MED data

3. medparsing_batchloop.m

       prepared MED data --> parsed_TAC_trials.mat

4. merge_photometry_TAC.m

       imported_photometry.mat + parsed_TAC_trials.mat --> merged_photometry_TAC.mat

5. plotTDT_types_of_trials.m

       merged_photometry_TAC.mat --> choice-specific subject-average IRLS MAT files

6. plotTDT_summary_figures.m

       subject-average MAT files --> compulsive vs non-compulsive summary figures

===========
IMPORTANT
===========

Always check the processing logs after each batch step!!

A session missing from the final analysis should be traceable to one of the earlier stages of the pipeline rather than being silently omitted.

QC warnings identify recordings that should be inspected but do not automatically indicate that the recording should be excluded.
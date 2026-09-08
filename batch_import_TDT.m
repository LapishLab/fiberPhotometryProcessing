%% Batch import TDT photometry recordings
% PURPOSE: imports TDT photometry data for all date-named session folders within a selected dataset directory
% INPUT: session folders containing a valid TDT block with storesListing
% OUTPUTS: imported_photometry.mat saved inside each session folder and TDT_import_log.csv summarizing processed, skipped, and failed sessions
% DEPENDENCIES: importTDT_GCaMP_RCaMP.m and TDTbin2mat.m
clear
close all
clc

%% If true, regenerate existing imported files
overwriteExisting = false;

%% Add folders containing TDTbin2mat and your importer
% addpath(genpath( ...
%    'C:\Users\leeha\Downloads\LapishLab\FiberTAC_Codes'))

%% Root folder containing all session folders
dataRoot = uigetdir; %'C:\Users\leeha\Downloads\LapishLab\MAVRS_data\Highest Spike (07-03, 07-17)';

%% Find all session folders
sessionFolders = dir(dataRoot);
sessionFolders = sessionFolders([sessionFolders.isdir]);
sessionFolders = sessionFolders( ...
    ~ismember({sessionFolders.name}, {'.', '..'}));

%% Only keep folders beginning with a date
keepSession = cellfun( ...
    @(name) ~isempty(regexp(name, ...
    '^\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}', 'once')), ...
    {sessionFolders.name});
sessionFolders = sessionFolders(keepSession);

%% Prepare processing log
nSessions = numel(sessionFolders);
status = strings(nSessions, 1);
message = strings(nSessions, 1);
tdtPathLog = strings(nSessions, 1);
outputPathLog = strings(nSessions, 1);

%% Loop through all sessions
for i = 1:nSessions
    sessionName = sessionFolders(i).name;
    sessionPath = fullfile(dataRoot, sessionName);
    fprintf('\n========================================\n')
    fprintf('Processing %d of %d\n', i, nSessions)
    fprintf('%s\n', sessionName)
    fprintf('========================================\n')

    %% Output file for this session
    outputFile = fullfile( ...
        sessionPath, ...
        'imported_photometry.mat');

    %% Skip sessions that were already imported
    if isfile(outputFile) && ~overwriteExisting
        fprintf('Imported photometry already exists. Skipping.\n')
        status(i) = "Skipped";
        message(i) = "Already imported";
        outputPathLog(i) = string(outputFile);
        continue
    end

    %% Find possible TDT block folders
    storeFiles = dir(fullfile( ...
        sessionPath, '**', 'storesListing.*'));
    if isempty(storeFiles)
        warning('No TDT block found for %s', sessionName)
        status(i) = "Skipped";
        message(i) = "No storesListing file found";
        continue
    end

    %% Get unique parent folders containing TDT data
    candidateFolders = unique(string({storeFiles.folder}));
    if numel(candidateFolders) > 1
        warning( ...
            'Multiple possible TDT blocks found for %s. Using first.', ...
            sessionName)
    end
    photoPath = char(candidateFolders(1));
    tdtPathLog(i) = string(photoPath);

    %% Import recording
    try
        photoData = importTDT_GCaMP_RCaMP(photoPath);
        %% Save imported data in session folder
        save(outputFile, 'photoData', '-v7.3')
        status(i) = "Processed";
        message(i) = "Import successful";
        outputPathLog(i) = string(outputFile);
        fprintf('Saved imported data:\n%s\n', outputFile)

    catch ME
        warning( ...
            'Could not process %s:\n%s', ...
            sessionName, ME.message)
        status(i) = "Failed";
        message(i) = string(ME.message);
    end
end

%% Save processing log
sessionNames = string({sessionFolders.name})';
processingLog = table( ...
    sessionNames, ...
    status, ...
    message, ...
    tdtPathLog, ...
    outputPathLog, ...
    'VariableNames', ...
    {'Session', 'Status', 'Message', ...
     'TDTPath', 'OutputFile'});
logFile = fullfile(dataRoot, 'TDT_import_log.csv');
writetable(processingLog, logFile)
disp(processingLog)
fprintf('\nSaved import log:\n%s\n', logFile)
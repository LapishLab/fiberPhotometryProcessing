function photoData = importTDT_GCaMP_RCaMP(photoPath)
%% importTDT_GCaMP
%imports one TDT block folder and extracts 415 + GCaMP + RCaMP channel.

%% Check that folder exists
if ~isfolder(photoPath)
    error('This folder does not exist: %s', photoPath);
end
fprintf('\nImporting TDT block:\n%s\n', photoPath)

%% Import TDT block
photoData = TDTbin2mat(photoPath);

%% Show stream names
disp('Available TDT streams:')
streamNames = fieldnames(photoData.streams);
disp(streamNames)

%% Show epoc/event names if present
if isfield(photoData, 'epocs')
    disp('Available TDT epocs:')
    disp(fieldnames(photoData.epocs))
end

%% Pick stream names
isoName = 'x415A';   % isosbestic/control
gcName  = 'x465A';   % GCaMP
rcName  = 'x560B';   % RCaMP

%% Check streams
if ~isfield(photoData.streams, isoName)
    error('Could not find 415 stream "%s".', isoName);
end

if ~isfield(photoData.streams, gcName)
    error('Could not find GCaMP stream "%s".', gcName);
end

if ~isfield(photoData.streams, rcName)
    error('Could not find RCaMP stream "%s".', rcName);
end

%% Pull photometry streams
photoData.iso = photoData.streams.(isoName).data;
photoData.gc  = photoData.streams.(gcName).data;
photoData.rc  = photoData.streams. (rcName).data;

%% Sampling rate
photoData.fs = photoData.streams.(gcName).fs;

%% Time vector
photoData.tm = 1/photoData.fs : 1/photoData.fs : length(photoData.gc)/photoData.fs;

%% PiSc event times
if isfield(photoData, 'epocs') && isfield(photoData.epocs, 'PiSc')
    photoData.cueTm  = photoData.epocs.PiSc.onset;
    photoData.cueOff = photoData.epocs.PiSc.offset;
else
    warning('No PiSc epoc found in: %s', photoPath)
    photoData.cueTm  = [];
    photoData.cueOff = [];
end

%% Summary
disp('TDT import complete.')
fprintf('Isosbestic samples: %d\n', length(photoData.iso))
fprintf('GCaMP samples: %d\n', length(photoData.gc))
fprintf('RCaMP samples: %d\n', length(photoData.rc))
fprintf('Sampling rate: %.4f Hz\n', photoData.fs)

end
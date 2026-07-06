function photoData = importTDT_GCaMP(photoPath)
%% importTDT_GCaMP
%imports one TDT block folder and extracts 415 + GCaMP channel.

%% Check that folder exists
if ~isfolder(photoPath)
    error(['This folder does not exist: ' photoPath]);
end

disp(['Importing TDT block: ' photoPath])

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

%% Check stream names exist
if ~isfield(photoData.streams, isoName)
    error(['Could not find 415 stream "' isoName '". Check printed stream names above.'])
end

if ~isfield(photoData.streams, gcName)
    error(['Could not find GCaMP stream "' gcName '". Check printed stream names above.'])
end

%% Pull photometry streams
photoData.iso = photoData.streams.(isoName).data;
photoData.gc  = photoData.streams.(gcName).data;

%% Sampling rate
photoData.fs = photoData.streams.(gcName).fs;

%% Time vector
photoData.tm = 1/photoData.fs : 1/photoData.fs : length(photoData.gc)/photoData.fs;

%% Cue Time
photoData.cueTm = photoData.epocs.PiSc.onset;
photoData.cueOff = photoData.epocs.PiSc.offset;

disp('TDT import complete.')
disp(['GCaMP samples: ' num2str(length(photoData.gc))])
disp(['Sampling rate: ' num2str(photoData.fs) ' Hz'])

end
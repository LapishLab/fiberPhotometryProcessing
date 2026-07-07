function photoData = importTDT_GCaMP_public(photoPath)
photoData = TDTbin2mat(photoPath);
isoName = 'x415A';   % isosbestic/control
gcName  = 'x465A';   % GCaMP
photoData.iso = photoData.streams.(isoName).data;
photoData.gc  = photoData.streams.(gcName).data;
photoData.fs = photoData.streams.(gcName).fs; %sampling rate
photoData.tm = 1/photoData.fs : 1/photoData.fs : length(photoData.gc)/photoData.fs; %time vector
photoData.cueTm = photoData.epocs.PiSc.onset; %cue time
photoData.cueOff = photoData.epocs.PiSc.offset;
end
function photoData = import_TDT_GCaMP(photoPath)

%% Inputs
% photoPath = path to a TDT block folder with x415A, x465A, and PiSc data

%% Outputs
% photoData = structure with:
%   iso = 415 nm isobestic signal 
%   gc = 465 nm GCaMP signal
%   fs = sampling frequency in Hz
%   tm = time vector in seconds
%   cueTm = PiSc onset time
%   cueOff = PiSc offset times

photoData = TDTbin2mat(photoPath);
isoName = 'x415A';   
gcName  = 'x465A';   
photoData.iso = photoData.streams.(isoName).data;
photoData.gc  = photoData.streams.(gcName).data;
photoData.fs = photoData.streams.(gcName).fs;
n = numel(photoData.gc);
start = photoData.streams.(gcName).startTime;
photoData.tm = linespace(0, n/photoData.fs, n) + start; %time vector
photoData.cueTm = photoData.epocs.PiSc.onset; 
photoData.cueOff = photoData.epocs.PiSc.offset;
end


%% DD example
parsed_med = load("box01_DD_2_R\med\med.mat");
dd = DD(parsed_med);
dd.set_sync_arrays("box01_DD_2_R\gpio\20251103_100519.csv")
dd.convert2posix()


%% RAP example
parsed_med = load("box01_RAP_AR\med\med.mat");
rap = RAP(parsed_med);
rap.set_sync_arrays("box01_RAP_AR\gpio\20251027_094757.csv")
rap.convert2posix()

%% RAP_No_Sync example
parsed_med = load("box01_RAP_AR\med\med.mat");
rap = RAP_No_Sync(parsed_med);

rap.set_sync_arrays("9:40:52")
rap.convert2posix()
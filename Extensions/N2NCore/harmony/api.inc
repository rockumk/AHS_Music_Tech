  MediaItem* (*AddMediaItemToTrack)(MediaTrack* tr);
  MediaItem_Take* (*AddTakeToMediaItem)(MediaItem* item);
  int (*CountTracks)(ReaProject* projOptional);
  void (*DeleteTrack)(MediaTrack* tr);
  bool (*GetSetMediaTrackInfo_String)(MediaTrack* tr, const char* parmname, char* stringNeedBig, bool setNewValue);
  MediaTrack* (*GetTrack)(ReaProject* proj, int trackidx);
  void (*InsertTrackAtIndex)(int idx, bool wantDefaults);
  void (*Main_OnCommand)(int command, int flag);
  bool (*SetMediaItemInfo_Value)(MediaItem* item, const char* parmname, double newvalue);
  void (*SetMediaItemSelected)(MediaItem* item, bool selected);
  bool (*SetMediaItemTake_Source)(MediaItem_Take* take, PCM_source* source);
  bool (*SetMediaTrackInfo_Value)(MediaTrack* tr, const char* parmname, double newvalue);
  int (*ShowMessageBox)(const char* msg, const char* title, int type);
  double (*TimeMap_GetMeasureInfo)(ReaProject* proj, int measure, double* qn_startOut, double* qn_endOut, int* timesig_numOut, int* timesig_denomOut, double* tempoOut);
  void (*TrackList_AdjustWindows)(bool isMinor);
  void (*Undo_BeginBlock)();
  void (*Undo_EndBlock)(const char* descchange, int extraflags);
  void (*UpdateArrange)();
static bool bind(reaper_plugin_info_t* r){
  if(!(AddMediaItemToTrack = (decltype(AddMediaItemToTrack))r->GetFunc("AddMediaItemToTrack"))) return false;
  if(!(AddTakeToMediaItem = (decltype(AddTakeToMediaItem))r->GetFunc("AddTakeToMediaItem"))) return false;
  if(!(CountTracks = (decltype(CountTracks))r->GetFunc("CountTracks"))) return false;
  if(!(DeleteTrack = (decltype(DeleteTrack))r->GetFunc("DeleteTrack"))) return false;
  if(!(GetSetMediaTrackInfo_String = (decltype(GetSetMediaTrackInfo_String))r->GetFunc("GetSetMediaTrackInfo_String"))) return false;
  if(!(GetTrack = (decltype(GetTrack))r->GetFunc("GetTrack"))) return false;
  if(!(InsertTrackAtIndex = (decltype(InsertTrackAtIndex))r->GetFunc("InsertTrackAtIndex"))) return false;
  if(!(Main_OnCommand = (decltype(Main_OnCommand))r->GetFunc("Main_OnCommand"))) return false;
  if(!(SetMediaItemInfo_Value = (decltype(SetMediaItemInfo_Value))r->GetFunc("SetMediaItemInfo_Value"))) return false;
  if(!(SetMediaItemSelected = (decltype(SetMediaItemSelected))r->GetFunc("SetMediaItemSelected"))) return false;
  if(!(SetMediaItemTake_Source = (decltype(SetMediaItemTake_Source))r->GetFunc("SetMediaItemTake_Source"))) return false;
  if(!(SetMediaTrackInfo_Value = (decltype(SetMediaTrackInfo_Value))r->GetFunc("SetMediaTrackInfo_Value"))) return false;
  if(!(ShowMessageBox = (decltype(ShowMessageBox))r->GetFunc("ShowMessageBox"))) return false;
  if(!(TimeMap_GetMeasureInfo = (decltype(TimeMap_GetMeasureInfo))r->GetFunc("TimeMap_GetMeasureInfo"))) return false;
  if(!(TrackList_AdjustWindows = (decltype(TrackList_AdjustWindows))r->GetFunc("TrackList_AdjustWindows"))) return false;
  if(!(Undo_BeginBlock = (decltype(Undo_BeginBlock))r->GetFunc("Undo_BeginBlock"))) return false;
  if(!(Undo_EndBlock = (decltype(Undo_EndBlock))r->GetFunc("Undo_EndBlock"))) return false;
  if(!(UpdateArrange = (decltype(UpdateArrange))r->GetFunc("UpdateArrange"))) return false;
 return true;
}
  ReaProject* (*EnumProjects)(int idx, char* projfnOutOptional, int projfnOutOptional_sz);
  int (*GetProjectStateChangeCount)(ReaProject* proj);
  int (*NamedCommandLookup)(const char* command_name);
  int (*TrackFX_AddByName)(MediaTrack* track, const char* fxname, bool recFX, int instantiate);
  int (*TrackFX_GetCount)(MediaTrack* track);
  bool (*TrackFX_GetFXName)(MediaTrack* track, int fx, char* bufOut, int bufOut_sz);
  double (*TrackFX_GetParamNormalized)(MediaTrack* track, int fx, int param);
  bool (*TrackFX_SetParamNormalized)(MediaTrack* track, int fx, int param, double value);
  void (*TrackFX_Show)(MediaTrack* track, int index, int showFlag);
  bool (*ValidatePtr2)(ReaProject* proj, void* pointer, const char* ctypename);
static bool bindPanel(reaper_plugin_info_t* r){
  if(!(EnumProjects = (decltype(EnumProjects))r->GetFunc("EnumProjects"))) return false;
  if(!(GetProjectStateChangeCount = (decltype(GetProjectStateChangeCount))r->GetFunc("GetProjectStateChangeCount"))) return false;
  if(!(NamedCommandLookup = (decltype(NamedCommandLookup))r->GetFunc("NamedCommandLookup"))) return false;
  if(!(TrackFX_AddByName = (decltype(TrackFX_AddByName))r->GetFunc("TrackFX_AddByName"))) return false;
  if(!(TrackFX_GetCount = (decltype(TrackFX_GetCount))r->GetFunc("TrackFX_GetCount"))) return false;
  if(!(TrackFX_GetFXName = (decltype(TrackFX_GetFXName))r->GetFunc("TrackFX_GetFXName"))) return false;
  if(!(TrackFX_GetParamNormalized = (decltype(TrackFX_GetParamNormalized))r->GetFunc("TrackFX_GetParamNormalized"))) return false;
  if(!(TrackFX_SetParamNormalized = (decltype(TrackFX_SetParamNormalized))r->GetFunc("TrackFX_SetParamNormalized"))) return false;
  if(!(TrackFX_Show = (decltype(TrackFX_Show))r->GetFunc("TrackFX_Show"))) return false;
  if(!(ValidatePtr2 = (decltype(ValidatePtr2))r->GetFunc("ValidatePtr2"))) return false;
 return true;
}

  int (*CountSelectedMediaItems)(ReaProject* proj);
  int (*CountTrackMediaItems)(MediaTrack* track);
  double (*GetMediaItemInfo_Value)(MediaItem* item, const char* parmname);
  MediaItem* (*GetSelectedMediaItem)(ReaProject* proj, int selitem);
  void* (*GetSetMediaItemInfo)(MediaItem* item, const char* parmname, void* setNewValue);
  MediaItem* (*GetTrackMediaItem)(MediaTrack* tr, int itemidx);
  bool (*GetTrackStateChunk)(MediaTrack* track, char* strNeedBig, int strNeedBig_sz, bool isundoOptional);
  void (*SelectAllMediaItems)(ReaProject* proj, bool selected);
  bool (*SetTrackStateChunk)(MediaTrack* track, const char* str, bool isundoOptional);
static bool bindImport(reaper_plugin_info_t* r){
  if(!(CountSelectedMediaItems = (decltype(CountSelectedMediaItems))r->GetFunc("CountSelectedMediaItems"))) return false;
  if(!(CountTrackMediaItems = (decltype(CountTrackMediaItems))r->GetFunc("CountTrackMediaItems"))) return false;
  if(!(GetMediaItemInfo_Value = (decltype(GetMediaItemInfo_Value))r->GetFunc("GetMediaItemInfo_Value"))) return false;
  if(!(GetSelectedMediaItem = (decltype(GetSelectedMediaItem))r->GetFunc("GetSelectedMediaItem"))) return false;
  if(!(GetSetMediaItemInfo = (decltype(GetSetMediaItemInfo))r->GetFunc("GetSetMediaItemInfo"))) return false;
  if(!(GetTrackMediaItem = (decltype(GetTrackMediaItem))r->GetFunc("GetTrackMediaItem"))) return false;
  if(!(GetTrackStateChunk = (decltype(GetTrackStateChunk))r->GetFunc("GetTrackStateChunk"))) return false;
  if(!(SelectAllMediaItems = (decltype(SelectAllMediaItems))r->GetFunc("SelectAllMediaItems"))) return false;
  if(!(SetTrackStateChunk = (decltype(SetTrackStateChunk))r->GetFunc("SetTrackStateChunk"))) return false;
 return true;
}

  int (*CountTakes)(MediaItem* item);
  MediaItem_Take* (*GetActiveTake)(MediaItem* item);
  PCM_source* (*GetMediaItemTake_Source)(MediaItem_Take* take);
  double (*GetMediaItemTakeInfo_Value)(MediaItem_Take* take, const char* parmname);
  double (*TimeMap2_QNToTime)(ReaProject* proj, double qn);
  void (*UpdateItemInProject)(MediaItem* item);
static bool bindDirect(reaper_plugin_info_t* r){
  if(!(CountTakes = (decltype(CountTakes))r->GetFunc("CountTakes"))) return false;
  if(!(GetActiveTake = (decltype(GetActiveTake))r->GetFunc("GetActiveTake"))) return false;
  if(!(GetMediaItemTake_Source = (decltype(GetMediaItemTake_Source))r->GetFunc("GetMediaItemTake_Source"))) return false;
  if(!(GetMediaItemTakeInfo_Value = (decltype(GetMediaItemTakeInfo_Value))r->GetFunc("GetMediaItemTakeInfo_Value"))) return false;
  if(!(TimeMap2_QNToTime = (decltype(TimeMap2_QNToTime))r->GetFunc("TimeMap2_QNToTime"))) return false;
  if(!(UpdateItemInProject = (decltype(UpdateItemInProject))r->GetFunc("UpdateItemInProject"))) return false;
 return true;
}


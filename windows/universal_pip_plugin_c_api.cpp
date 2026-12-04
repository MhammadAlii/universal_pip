#include "include/universal_pip/universal_pip_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "universal_pip_plugin.h"

void UniversalPipPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  universal_pip::UniversalPipPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}

// AttainmentModule.cpp - the whole native side of Attainment.
//
// Everything else (the hook, the renderer, the shared texture cache, the Lua API) is nui
// (https://github.com/jintawk/nui, BSD 3-Clause, see NUI-LICENSE), an unchanged copy of which is in
// nui/. Build with build.sh (or build.bat on Windows); the result is libs/_attainment.dll.
#include <windows.h>

#include "host.hpp"

namespace {
// name: what nui's status() and other nui addons see (15 characters at most).
// version: what nui.version() returns. Bump it when this file or nui/ changes.
nui::HostConfig const kConfig {"attainment", "1.0"};
}  // namespace

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_DETACH) nui::host_detach();
    return TRUE;
}

extern "C" __declspec(dllexport) int __cdecl luaopen__attainment(lua_State* L) {
    return nui::host_open(L, kConfig);
}

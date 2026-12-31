#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {

bool HasVersionFlag() {
  for (int i = 1; i < __argc; ++i) {
    if (__wargv[i] != nullptr &&
        (::wcscmp(__wargv[i], L"-version") == 0 ||
         ::wcscmp(__wargv[i], L"--version") == 0)) {
      return true;
    }
  }
  return false;
}

// Trae al frente la ventana de la instancia que ya está abierta.
void FocusExistingWindow() {
  HWND existing = nullptr;
  // La ventana se crea al principio del arranque; se espera un poco por si la
  // primera instancia todavía está abriendo.
  for (int i = 0; i < 100; ++i) {
    existing =
        ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"jiruhub");
    if (existing != nullptr) {
      break;
    }
    ::Sleep(50);
  }
  if (existing == nullptr) {
    return;
  }
  // Windows solo deja robar el foco al proceso en primer plano; al enlazar la
  // entrada de este hilo con la del hilo en primer plano, SetForegroundWindow
  // sí funciona aunque la segunda instancia arranque en segundo plano.
  const HWND foreground = ::GetForegroundWindow();
  const DWORD foreground_thread = foreground != nullptr
      ? ::GetWindowThreadProcessId(foreground, nullptr)
      : 0;
  const DWORD current_thread = ::GetCurrentThreadId();
  bool attached = false;
  if (foreground_thread != 0 && foreground_thread != current_thread) {
    attached = ::AttachThreadInput(current_thread, foreground_thread, TRUE) != 0;
  }
  if (::IsIconic(existing)) {
    ::ShowWindow(existing, SW_RESTORE);
  } else {
    ::ShowWindow(existing, SW_SHOW);
  }
  ::BringWindowToTop(existing);
  ::SetForegroundWindow(existing);
  // Refuerzo extra: es el mismo cambio de foco que hace Alt+Tab.
  ::SwitchToThisWindow(existing, TRUE);
  if (attached) {
    ::AttachThreadInput(current_thread, foreground_thread, FALSE);
  }
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Instancia única: si JiruHub ya está abierto, se enfoca su ventana y se
  // sale antes de crear el motor de Flutter. Así no se queda una segunda
  // ventana oculta esperando el lock de Isar ni se inician dos motores
  // gráficos a la vez (que en drivers Intel pueden provocar un fallo).
  // El mutex se mantiene abierto mientras viva el proceso.
  HANDLE instance_mutex = nullptr;
  if (!HasVersionFlag()) {
    instance_mutex =
        ::CreateMutexW(nullptr, TRUE, L"Local\\JiruHub.SingleInstance");
    if (instance_mutex != nullptr &&
        ::GetLastError() == ERROR_ALREADY_EXISTS) {
      ::CloseHandle(instance_mutex);
      FocusExistingWindow();
      return EXIT_SUCCESS;
    }
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"jiruhub", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}

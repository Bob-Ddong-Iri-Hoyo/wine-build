#define WIN32_LEAN_AND_MEAN
#include <windows.h>

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, WCHAR *command_line, int show)
{
    (void)instance;
    (void)previous;
    (void)command_line;
    (void)show;

    Sleep(INFINITE);
    return 0;
}

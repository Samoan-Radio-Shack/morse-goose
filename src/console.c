/* So the frame's box-drawing characters show in the Windows console. Nothing to do elsewhere. */
#ifdef _WIN32
#include <windows.h>
void morse_utf8_console(void) { SetConsoleOutputCP(CP_UTF8); }
#else
void morse_utf8_console(void) {}
#endif

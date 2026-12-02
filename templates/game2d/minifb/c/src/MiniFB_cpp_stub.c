// Stands in for MiniFB_cpp.cpp, the C++ interface of MiniFB, which is left out so that a program needs no C++ runtime:
// the platform code calls release_cpp_stub when a window closes.
struct mfb_window;
void release_cpp_stub(struct mfb_window *window);

void release_cpp_stub(struct mfb_window *window)
{
    (void) window;
}

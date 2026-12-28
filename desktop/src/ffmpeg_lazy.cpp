// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

// FFmpeg's libraries opened on first use (ffmpeg_lazy.h, TASK-0492).
#include "ffmpeg_lazy.h"

#ifdef _WIN32
#include <QtCore/qt_windows.h>
#else
#include <dlfcn.h>
#endif
#include <initializer_list>

extern "C" {
#include <libavfilter/version.h>
#include <libavformat/version.h>
#include <libavutil/version.h>
#include <libswscale/version.h>
}

namespace {

#define OST_FF_STR2(x) #x
#define OST_FF_STR(x) OST_FF_STR2(x)
// Each library by the major version OST was built against: its ABI, the
// name the linker would have recorded.
#ifdef _WIN32
#define OST_FF_SONAME(name, major) #name "-" OST_FF_STR(major) ".dll"
#elif defined(__APPLE__)
#ifdef OST_FFMPEG_LIBDIR
#define OST_FF_SONAME(name, major) OST_FFMPEG_LIBDIR "/lib" #name "." OST_FF_STR(major) ".dylib"
#else
#define OST_FF_SONAME(name, major) "lib" #name "." OST_FF_STR(major) ".dylib"
#endif
#else
#define OST_FF_SONAME(name, major) "lib" #name ".so." OST_FF_STR(major)
#endif

struct Libs
{
    void *avutil = nullptr;
    void *avcodec = nullptr;
    void *avformat = nullptr;
    void *avfilter = nullptr;
    void *swscale = nullptr;
    /// When a library or a function is missing: the ones opened are closed
    /// again, so nothing of FFmpeg stays loaded for nothing.
    void close() noexcept
    {
        for (void *h : {swscale, avfilter, avformat, avcodec, avutil})
            if (h)
#ifdef _WIN32
                FreeLibrary(static_cast<HMODULE>(h));
#else
                dlclose(h);
#endif
    }
};

OstFfmpeg table;
bool loaded = false;

void load() noexcept
{
    Libs libs;
    // (Once all are there, they stay open for the rest of the run, as linked
    // ones do.)
#ifdef _WIN32
    const auto open = [](const char *name) {
        return LoadLibraryExA(name, nullptr, LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
    };
    const auto symbol = [](void *h, const char *name) { return GetProcAddress(static_cast<HMODULE>(h), name); };
#else
    const auto open = [](const char *soname) { return dlopen(soname, RTLD_NOW | RTLD_LOCAL); };
    const auto symbol = dlsym;
#endif
    libs.avutil = open(OST_FF_SONAME(avutil, LIBAVUTIL_VERSION_MAJOR));
    libs.avcodec = open(OST_FF_SONAME(avcodec, LIBAVCODEC_VERSION_MAJOR));
    libs.avformat = open(OST_FF_SONAME(avformat, LIBAVFORMAT_VERSION_MAJOR));
    libs.avfilter = open(OST_FF_SONAME(avfilter, LIBAVFILTER_VERSION_MAJOR));
    libs.swscale = open(OST_FF_SONAME(swscale, LIBSWSCALE_VERSION_MAJOR));
    if (!libs.avutil || !libs.avcodec || !libs.avformat || !libs.avfilter || !libs.swscale) {
        libs.close();
        return;
    }
    OstFfmpeg t;
    bool all = true;
#define OST_FF_LOAD(lib, name) \
    t.name = reinterpret_cast<decltype(t.name)>(symbol(libs.lib, #name)); \
    all = all && t.name;
    OST_FFMPEG_FUNCTIONS(OST_FF_LOAD)
#undef OST_FF_LOAD
    if (!all) {
        libs.close();
        return;
    }
    table = t;
    loaded = true;
}

} // namespace

const OstFfmpeg *ost_ffmpeg() noexcept
{
    // (A function's static is set up once, by the first caller, and the
    // others wait for it.)
    static const bool ok = (load(), loaded);
    return ok ? &table : nullptr;
}

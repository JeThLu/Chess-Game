#define _POSIX_C_SOURCE 200809L
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    Display *dpy;
    Window win;
    GC gc;
    XImage *img;
    uint32_t *pixels;
    Atom wm_delete;
    int width;
    int height;
} WinFb;

/* Event codes returned by winfb_poll */
enum {
    WINFB_EV_NONE  = 0,
    WINFB_EV_QUIT  = 1,
    WINFB_EV_KEY   = 2,
    WINFB_EV_RESIZE = 3
};

/*
 * Opens a window and allocates a width*height ARGB (0xAARRGGBB) framebuffer.
 * Returns a non-zero handle on success, 0 on failure.
 */
uint64_t winfb_open(int32_t width, int32_t height, const char *title) {
    if (width <= 0 || height <= 0) return 0;

    Display *dpy = XOpenDisplay(NULL);
    if (!dpy) return 0;

    int screen = DefaultScreen(dpy);
    Window root = RootWindow(dpy, screen);

    Window win = XCreateSimpleWindow(
        dpy, root, 0, 0, (unsigned int)width, (unsigned int)height, 1,
        BlackPixel(dpy, screen), BlackPixel(dpy, screen)
    );
    if (!win) {
        XCloseDisplay(dpy);
        return 0;
    }

    XStoreName(dpy, win, title ? title : "winfb");
    XSelectInput(dpy, win, ExposureMask | KeyPressMask | StructureNotifyMask);

    Atom wm_delete = XInternAtom(dpy, "WM_DELETE_WINDOW", False);
    XSetWMProtocols(dpy, win, &wm_delete, 1);

    XMapWindow(dpy, win);

    GC gc = XCreateGC(dpy, win, 0, NULL);
    uint32_t *pixels = (uint32_t *)calloc((size_t)width * (size_t)height, sizeof(uint32_t));
    if (!pixels) {
        XFreeGC(dpy, gc);
        XDestroyWindow(dpy, win);
        XCloseDisplay(dpy);
        return 0;
    }

    XImage *img = XCreateImage(
        dpy, DefaultVisual(dpy, screen), (unsigned int)DefaultDepth(dpy, screen),
        ZPixmap, 0, (char *)pixels, (unsigned int)width, (unsigned int)height,
        32, width * 4
    );
    if (!img) {
        free(pixels);
        XFreeGC(dpy, gc);
        XDestroyWindow(dpy, win);
        XCloseDisplay(dpy);
        return 0;
    }

    XFlush(dpy);

    WinFb *fb = (WinFb *)calloc(1, sizeof(WinFb));
    if (!fb) {
        img->data = NULL;
        XDestroyImage(img);
        free(pixels);
        XFreeGC(dpy, gc);
        XDestroyWindow(dpy, win);
        XCloseDisplay(dpy);
        return 0;
    }

    fb->dpy = dpy;
    fb->win = win;
    fb->gc = gc;
    fb->img = img;
    fb->pixels = pixels;
    fb->wm_delete = wm_delete;
    fb->width = width;
    fb->height = height;

    return (uint64_t)(uintptr_t)fb;
}

/* Returns pointer to uint32_t ARGB framebuffer (width * height elements). */
uint32_t *winfb_pixels(uint64_t handle) {
    WinFb *fb = (WinFb *)(uintptr_t)handle;
    return fb ? fb->pixels : NULL;
}

/* Blits framebuffer to the window. */
void winfb_present(uint64_t handle) {
    WinFb *fb = (WinFb *)(uintptr_t)handle;
    if (!fb || !fb->dpy || !fb->img) return;
    XPutImage(
        fb->dpy, fb->win, fb->gc, fb->img,
        0, 0, 0, 0, (unsigned int)fb->width, (unsigned int)fb->height
    );
    XFlush(fb->dpy);
}

/*
 * Polls one pending event (non-blocking).
 * If out_code is non-NULL and event is WINFB_EV_KEY, writes X11 KeySym.
 */
int32_t winfb_poll(uint64_t handle, uint64_t *out_code) {
    WinFb *fb = (WinFb *)(uintptr_t)handle;
    if (!fb || !fb->dpy) return WINFB_EV_QUIT;

    while (XPending(fb->dpy) > 0) {
        XEvent ev;
        XNextEvent(fb->dpy, &ev);

        if (ev.type == DestroyNotify) {
            return WINFB_EV_QUIT;
        }
        if (ev.type == ClientMessage) {
            if ((Atom)ev.xclient.data.l[0] == fb->wm_delete) {
                return WINFB_EV_QUIT;
            }
        }
        if (ev.type == KeyPress) {
            KeySym ks = XLookupKeysym(&ev.xkey, 0);
            if (out_code) *out_code = (uint64_t)ks;
            return WINFB_EV_KEY;
        }
        if (ev.type == ConfigureNotify) {
            int new_w = ev.xconfigure.width;
            int new_h = ev.xconfigure.height;
            if (new_w > 0 && new_h > 0 && (new_w != fb->width || new_h != fb->height)) {
                uint32_t *new_pixels = (uint32_t *)calloc((size_t)new_w * (size_t)new_h, sizeof(uint32_t));
                if (new_pixels) {
                    int screen = DefaultScreen(fb->dpy);
                    XImage *new_img = XCreateImage(
                        fb->dpy, DefaultVisual(fb->dpy, screen),
                        (unsigned int)DefaultDepth(fb->dpy, screen),
                        ZPixmap, 0, (char *)new_pixels,
                        (unsigned int)new_w, (unsigned int)new_h,
                        32, new_w * 4
                    );
                    if (new_img) {
                        /* Copy overlapping top-left region so existing content doesn't vanish */
                        int copy_w = new_w < fb->width ? new_w : fb->width;
                        int copy_h = new_h < fb->height ? new_h : fb->height;
                        for (int y = 0; y < copy_h; y++) {
                            memcpy(
                                &new_pixels[(size_t)y * (size_t)new_w],
                                &fb->pixels[(size_t)y * (size_t)fb->width],
                                (size_t)copy_w * sizeof(uint32_t)
                            );
                        }

                        if (fb->img) {
                            fb->img->data = NULL;
                            XDestroyImage(fb->img);
                        }
                        free(fb->pixels);

                        fb->pixels = new_pixels;
                        fb->img = new_img;
                        fb->width = new_w;
                        fb->height = new_h;

                        if (out_code) {
                            *out_code = ((uint64_t)(uint32_t)new_w << 32) | (uint32_t)new_h;
                        }
                        return WINFB_EV_RESIZE;
                    }
                    free(new_pixels);
                }
            }
        }
    }
    return WINFB_EV_NONE;
}

int32_t winfb_width(uint64_t handle) {
    WinFb *fb = (WinFb *)(uintptr_t)handle;
    return fb ? (int32_t)fb->width : 0;
}

int32_t winfb_height(uint64_t handle) {
    WinFb *fb = (WinFb *)(uintptr_t)handle;
    return fb ? (int32_t)fb->height : 0;
}

/* Destroys window and frees resources. */
void winfb_close(uint64_t handle) {
    WinFb *fb = (WinFb *)(uintptr_t)handle;
    if (!fb) return;

    if (fb->img) {
        fb->img->data = NULL;
        XDestroyImage(fb->img);
    }
    free(fb->pixels);
    if (fb->gc) XFreeGC(fb->dpy, fb->gc);
    if (fb->win) XDestroyWindow(fb->dpy, fb->win);
    if (fb->dpy) XCloseDisplay(fb->dpy);
    free(fb);
}
